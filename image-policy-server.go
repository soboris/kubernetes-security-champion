package main

import (
	"context"
	"crypto"
	"crypto/ecdsa"
	"crypto/tls"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"strings"

	"github.com/google/go-containerregistry/pkg/name"
	"github.com/google/go-containerregistry/pkg/v1/remote"
	admissionv1 "k8s.io/api/admission/v1"
	corev1 "k8s.io/api/core/v1"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"

	"github.com/sigstore/cosign/v2/pkg/cosign"
	"github.com/sigstore/sigstore/pkg/cryptoutils"
	"github.com/sigstore/sigstore/pkg/signature"
	ociremote "github.com/sigstore/cosign/v2/pkg/oci/remote"
)

const publicKeyPEM = `-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEL++lFUaWWn2sxWZnVuT5yZu+bysa
UDPjIGeF6fJmTutKFo96E/U8WRxWxQIrUoPHvMNrxdV2q/xiRznDv81W5g==
-----END PUBLIC KEY-----`

var allowedRegistries = []string{
	"kind-registry:5000/",
}

func main() {
	cert, err := tls.LoadX509KeyPair("/certs/tls.crt", "/certs/tls.key")
	if err != nil {
		log.Fatalf("failed to load certs: %v", err)
	}
	mux := http.NewServeMux()
	mux.HandleFunc("/validate", handleValidate)
	server := &http.Server{
		Addr:      ":8443",
		Handler:   mux,
		TLSConfig: &tls.Config{Certificates: []tls.Certificate{cert}},
	}
	log.Println("Starting webhook server on port 8443")
	log.Fatal(server.ListenAndServeTLS("", ""))
}

func handleValidate(w http.ResponseWriter, r *http.Request) {
	var review admissionv1.AdmissionReview
	if err := json.NewDecoder(r.Body).Decode(&review); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	response := admissionv1.AdmissionResponse{UID: review.Request.UID}
	var pod corev1.Pod
	if err := json.Unmarshal(review.Request.Object.Raw, &pod); err != nil {
		response.Allowed = false
		response.Result = &metav1.Status{Message: "Failed to parse pod"}
	} else {
		allowed, reason := validateImages(pod)
		response.Allowed = allowed
		if !allowed {
			response.Result = &metav1.Status{Code: 403, Message: reason}
		}
	}
	review.Response = &response
	json.NewEncoder(w).Encode(review)
}

func validateImages(pod corev1.Pod) (bool, string) {
	for _, c := range append(pod.Spec.InitContainers, pod.Spec.Containers...) {
		if !isAllowedRegistry(c.Image) {
			if err := verifySignature(c.Image); err != nil {
				return false, fmt.Sprintf("image %q failed signature verification: %v", c.Image, err)
			}
		}
	}
	return true, ""
}

func isAllowedRegistry(image string) bool {
	for _, prefix := range allowedRegistries {
		if strings.HasPrefix(image, prefix) {
			return true
		}
	}
	return false
}

func remoteOpts(insecure bool) []ociremote.Option {
	t := &http.Transport{TLSClientConfig: &tls.Config{InsecureSkipVerify: insecure}}
	return []ociremote.Option{ociremote.WithRemoteOptions(remote.WithTransport(t))}
}

func verifySignature(image string) error {
	isInsecure := strings.HasPrefix(image, "localhost:")
	var parseOpts []name.Option
	if isInsecure {
		parseOpts = append(parseOpts, name.Insecure)
	}
	ref, err := name.ParseReference(image, parseOpts...)
	if err != nil {
		return err
	}

	pubKey, err := cryptoutils.UnmarshalPEMToPublicKey([]byte(publicKeyPEM))
	if err != nil {
		return err
	}
	verifier, err := signature.LoadVerifier(pubKey, crypto.SHA256)
	if err != nil {
		return err
	}

	opts := remoteOpts(isInsecure)

	// Try new bundle format (cosign v3: OCI referrers + DSSE envelope)
	if err := verifyBundleReferrers(ref, pubKey.(*ecdsa.PublicKey), opts); err == nil {
		return nil
	}

	// Fall back to classic cosign signature format
	_, _, err = cosign.VerifyImageSignatures(context.Background(), ref, &cosign.CheckOpts{
		SigVerifier:        verifier,
		IgnoreTlog:         true,
		IgnoreSCT:          true,
		RegistryClientOpts: opts,
	})
	return err
}

// verifyBundleReferrers verifies cosign v3 bundle signatures stored as OCI referrers.
func verifyBundleReferrers(ref name.Reference, pubKey *ecdsa.PublicKey, opts []ociremote.Option) error {
	digest, err := ociremote.ResolveDigest(ref, opts...)
	if err != nil {
		return err
	}
	index, err := ociremote.Referrers(digest, "application/vnd.dev.sigstore.bundle.v0.3+json", opts...)
	if err != nil {
		return err
	}
	if len(index.Manifests) == 0 {
		return fmt.Errorf("no bundle referrers found")
	}
	for _, m := range index.Manifests {
		bundleRef, err := name.NewDigest(digest.Repository.String() + "@" + m.Digest.String())
		if err != nil {
			continue
		}
		if err := verifyOneBundle(bundleRef, digest.Identifier(), pubKey); err == nil {
			return nil
		}
	}
	return fmt.Errorf("no valid bundle signature found")
}

type sigstoreBundle struct {
	DSSEEnvelope struct {
		PayloadType string `json:"payloadType"`
		Payload     string `json:"payload"`
		Signatures  []struct {
			Sig string `json:"sig"`
		} `json:"signatures"`
	} `json:"dsseEnvelope"`
}

type inTotoStatement struct {
	Subject []struct {
		Digest map[string]string `json:"digest"`
	} `json:"subject"`
}

func verifyOneBundle(bundleRef name.Digest, expectedDigest string, pubKey *ecdsa.PublicKey) error {
	insecure := strings.Contains(bundleRef.String(), "localhost:")
	t := &http.Transport{TLSClientConfig: &tls.Config{InsecureSkipVerify: insecure}}

	img, err := remote.Image(bundleRef, remote.WithTransport(t))
	if err != nil {
		return err
	}
	layers, err := img.Layers()
	if err != nil || len(layers) == 0 {
		return fmt.Errorf("no layers in bundle")
	}
	rc, err := layers[0].Uncompressed()
	if err != nil {
		return err
	}
	defer rc.Close()

	var bundle sigstoreBundle
	if err := json.NewDecoder(rc).Decode(&bundle); err != nil {
		return err
	}
	env := bundle.DSSEEnvelope
	if len(env.Signatures) == 0 {
		return fmt.Errorf("no signatures in bundle")
	}

	payloadBytes, err := base64.StdEncoding.DecodeString(env.Payload)
	if err != nil {
		return err
	}
	sigBytes, err := base64.StdEncoding.DecodeString(env.Signatures[0].Sig)
	if err != nil {
		return err
	}

	// Verify DSSE signature: SHA256(PAE("DSSEv1", payloadType, payload))
	pae := []byte(fmt.Sprintf("DSSEv1 %d %s %d ", len(env.PayloadType), env.PayloadType, len(payloadBytes)) + string(payloadBytes))
	h := crypto.SHA256.New()
	h.Write(pae)
	if !ecdsa.VerifyASN1(pubKey, h.Sum(nil), sigBytes) {
		return fmt.Errorf("ECDSA signature verification failed")
	}

	// Verify the payload subject matches the expected image digest
	var stmt inTotoStatement
	if err := json.Unmarshal(payloadBytes, &stmt); err != nil {
		return err
	}
	for _, subj := range stmt.Subject {
		if subj.Digest["sha256"] == strings.TrimPrefix(expectedDigest, "sha256:") {
			return nil
		}
	}
	return fmt.Errorf("image digest mismatch in bundle subject")
}

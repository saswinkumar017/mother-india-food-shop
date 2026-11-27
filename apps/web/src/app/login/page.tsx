"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { VStack, HStack } from "@astryxdesign/core/Layout";
import { Grid } from "@astryxdesign/core/Grid";
import { Center } from "@astryxdesign/core/Center";
import { Card } from "@astryxdesign/core/Card";
import { Section } from "@astryxdesign/core/Section";
import { Text } from "@astryxdesign/core/Text";
import { TextInput } from "@astryxdesign/core/TextInput";
import { Button } from "@astryxdesign/core/Button";
import { Divider } from "@astryxdesign/core/Divider";
import { Link } from "@astryxdesign/core/Link";
import { Theme } from "@astryxdesign/core/theme";
import { themes, defaultThemeSlug } from "@/astryx-themes";
import { useSession } from "@/components/session-provider";

const googleMark = (
  <svg width="18" height="18" viewBox="0 0 48 48" aria-hidden="true">
    <path fill="#EA4335" d="M24 9.5c3.5 0 6.6 1.2 9 3.6l6.7-6.7C35.6 2.6 30.2 0 24 0 14.6 0 6.5 5.4 2.6 13.2l7.8 6.1C12.3 13.3 17.6 9.5 24 9.5Z" />
    <path fill="#4285F4" d="M46.9 24.6c0-1.6-.2-3.2-.5-4.6H24v9.1h12.9c-.6 3.1-2.4 5.7-5.1 7.5l7.9 6.1c4.6-4.2 7.2-10.5 7.2-18.1Z" />
    <path fill="#FBBC05" d="M10.4 28.7A14.5 14.5 0 0 1 9.6 24c0-1.6.3-3.2.8-4.7l-7.8-6.1A24 24 0 0 0 0 24c0 3.9.9 7.5 2.6 10.8l7.8-6.1Z" />
    <path fill="#34A853" d="M24 48c6.2 0 11.5-2 15.3-5.5l-7.9-6.1c-2.2 1.5-5 2.3-8.4 2.3-6.4 0-11.7-3.8-13.6-9.3l-7.8 6.1C6.5 42.6 14.6 48 24 48Z" />
  </svg>
);

export default function LoginPage() {
  const { signIn, signInWithGoogle, signUp, setRole, isFirebase, role } = useSession();
  const router = useRouter();
  const [mode, setMode] = useState<"signin" | "signup">("signin");
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");

  async function google() {
    setBusy(true);
    setMessage("");
    try {
      await signInWithGoogle();
      router.push("/account");
    } catch (error) {
      const code = error instanceof Error ? error.message : "google_signin_failed";
      setMessage(code === "auth/popup-closed-by-user" ? "Google sign-in was cancelled." : "Google sign-in is unavailable right now. Use email and password instead.");
    } finally {
      setBusy(false);
    }
  }

  async function submit() {
    setBusy(true);
    setMessage("");
    try {
      if (mode === "signup") await signUp(email, password, name);
      else await signIn(email, password);
      router.push("/account");
    } catch (error) {
      const code = error instanceof Error ? error.message : "auth_failed";
      const friendly: Record<string, string> = {
        "auth/invalid-email": "Enter a valid email address.",
        "auth/missing-password": "Enter your password.",
        "auth/weak-password": "Use at least 6 characters.",
        "auth/email-already-in-use": "That email already has an account. Sign in instead.",
        "auth/invalid-credential": "Email or password is incorrect.",
        "auth/user-not-found": "No account found for that email.",
        "auth/wrong-password": "Email or password is incorrect.",
      };
      setMessage(friendly[code] ?? "Could not sign in. Please try again.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <Theme theme={themes[defaultThemeSlug]}>
      <Center axis="both" padding={6} className="mi-auth-surface">
        <Card padding={0} width="100%">
          <Grid columns={{ minWidth: 260, repeat: "fit" }} gap={0} align="stretch">
            <Section variant="transparent" padding={6} height="100%">
              <VStack gap={4} width="100%" hAlign="stretch">
                <HStack gap={3} vAlign="center">
                  {/* Logo carries the counter identity; no icon font needed. */}
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src="/images/logo.png" alt="Mother India Food Shop" width={44} height={44} />
                  <VStack gap={0}>
                    <Text type="body" weight="bold">Mother India</Text>
                    <Text type="supporting" color="secondary">Fresh from the counter</Text>
                  </VStack>
                </HStack>

                <VStack gap={1}>
                  <Text type="display-1" as="h1">
                    {mode === "signin" ? "Welcome back." : "Join the counter."}
                  </Text>
                  <Text type="body" color="secondary" className="mi-auth-tamil">
                    {mode === "signin" ? "உங்கள் கணக்கிற்கு மீண்டும் வரவேற்கிறோம்" : "முன் ஆர்டர்களுக்கு ஒரு கணக்கு உருவாக்கவும்"}
                  </Text>
                </VStack>

                <Grid columns={2} gap={2}>
                  <Button
                    label="Sign in"
                    variant={mode === "signin" ? "primary" : "secondary"}
                    onClick={() => { setMode("signin"); setMessage(""); }}
                  />
                  <Button
                    label="Create account"
                    variant={mode === "signup" ? "primary" : "secondary"}
                    onClick={() => { setMode("signup"); setMessage(""); }}
                  />
                </Grid>

                <Button
                  label="Continue with Google"
                  variant="secondary"
                  size="lg"
                  icon={googleMark}
                  isLoading={busy}
                  onClick={google}
                />

                <Divider label="Or use email" />

                <VStack gap={3} width="100%">
                  {mode === "signup" && (
                    <TextInput
                      label="Your name"
                      placeholder="Your name"
                      value={name}
                      onChange={setName}
                      size="lg"
                    />
                  )}
                  <TextInput
                    label="Email address"
                    type="email"
                    autoComplete="email"
                    placeholder="you@example.com"
                    value={email}
                    onChange={setEmail}
                    size="lg"
                  />
                  <TextInput
                    label="Password"
                    type="password"
                    autoComplete={mode === "signup" ? "new-password" : "current-password"}
                    placeholder="At least 6 characters"
                    value={password}
                    onChange={setPassword}
                    size="lg"
                  />
                  <Button
                    label={mode === "signup" ? "Create my account" : "Sign in"}
                    variant="primary"
                    size="lg"
                    isLoading={busy}
                    onClick={submit}
                  />
                </VStack>

                {message && <p role="alert" className="mi-auth-error">{message}</p>}
                {isFirebase && (
                  <Text type="supporting" color="secondary">
                    Signed in with Firebase as {email || "your account"}.
                  </Text>
                )}

                <Divider />
                <VStack gap={2}>
                  <Text type="supporting" color="secondary">Local demo access</Text>
                  <Grid columns={3} gap={2}>
                    {(["guest", "regular", "admin"] as const).map((option) => (
                      <Button
                        key={option}
                        label={option === "regular" ? "Regular" : option === "admin" ? "Admin" : "Guest"}
                        variant={role === option && !isFirebase ? "primary" : "secondary"}
                        size="sm"
                        onClick={() => {
                          setRole(option);
                          router.push(option === "admin" ? "/admin" : option === "regular" ? "/account" : "/");
                        }}
                      />
                    ))}
                  </Grid>
                </VStack>

                <Text type="supporting" color="secondary">
                  Your privilege card, preorders and statements live here.{' '}
                  <Link href="/visit" type="supporting">Visit the shop</Link>
                </Text>
              </VStack>
            </Section>

            <Section variant="transparent" padding={0} height="100%" className="mi-auth-hero">
              <VStack gap={2} hAlign="center" height="100%">
                <Text type="display-1" as="h2">A reason to smile.</Text>
                <Text type="body">Sweets, halwa and hot bakery — made at our family counter.</Text>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src="/images/hero-festive-sweets.jpg" alt="Festive sweets at Mother India" />
              </VStack>
            </Section>
          </Grid>
        </Card>
      </Center>
    </Theme>
  );
}

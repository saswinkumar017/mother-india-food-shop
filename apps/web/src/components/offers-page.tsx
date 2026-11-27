"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { VStack, HStack } from "@astryxdesign/core/Layout";
import { Grid } from "@astryxdesign/core/Grid";
import { Card } from "@astryxdesign/core/Card";
import { Section } from "@astryxdesign/core/Section";
import { Text } from "@astryxdesign/core/Text";
import { Heading } from "@astryxdesign/core/Heading";
import { Button } from "@astryxdesign/core/Button";
import { Spinner } from "@astryxdesign/core/Spinner";
import { Theme } from "@astryxdesign/core/theme";
import { themes, defaultThemeSlug } from "@/astryx-themes";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import type { Offer } from "@/lib/types";

function valueLabel(offer: Offer) {
  return offer.kind === "percent" ? `${(offer.percentBps ?? 0) / 100}% off` : `${formatINR(offer.flatOffPaise ?? 0)} off`;
}

export function OffersPage() {
  const { api, role } = useSession();
  const router = useRouter();
  const [offers, setOffers] = useState<Offer[]>([]);
  const [state, setState] = useState<"loading" | "ready" | "error">("loading");

  function load() {
    setState("loading");
    api("/offers")
      .then((response) => {
        if (!response.ok) throw new Error("offers_failed");
        return response.json() as Promise<{ offers: Offer[] }>;
      })
      .then((data) => {
        setOffers(data.offers);
        setState("ready");
      })
      .catch(() => setState("error"));
  }

  useEffect(() => {
    let live = true;
    api("/offers")
      .then((response) => {
        if (!response.ok) throw new Error("offers_failed");
        return response.json() as Promise<{ offers: Offer[] }>;
      })
      .then((data) => {
        if (live) {
          setOffers(data.offers);
          setState("ready");
        }
      })
      .catch(() => {
        if (live) setState("error");
      });
    return () => { live = false; };
  }, [api]);

  const memberOffers = offers.filter((offer) => offer.audience === "regular");
  const publicOffers = offers.filter((offer) => offer.audience === "public");
  const isGuest = role === "guest";

  return (
    <Theme theme={themes[defaultThemeSlug]}>
      <Section variant="transparent" padding={6} className="mi-offers-stage">
        <VStack gap={6} width="100%">
          {state === "loading" && (
            <VStack gap={3} hAlign="center" width="100%">
              <Spinner />
              <Text type="body">Reading the offer board…</Text>
            </VStack>
          )}

          {state === "error" && (
            <VStack gap={3} hAlign="center" width="100%">
              <Heading level={2}>The board is out of reach</Heading>
              <Text type="body">Check your connection and try again.</Text>
              <Button label="Try again" variant="primary" onClick={load} />
            </VStack>
          )}

          {state === "ready" && (
            <>
              <VStack gap={1}>
                <Text type="supporting">For everyone</Text>
                <Heading level={2}>A reason to smile.</Heading>
                <Text type="body">Set by the shop, not by code. No card needed.</Text>
              </VStack>

              <Grid columns={{ minWidth: 280, repeat: "fit" }} gap={3}>
                {publicOffers.map((offer) => (
                  <Card key={offer.id} padding={0} width="100%">
                    <VStack gap={0} width="100%">
                      <div>
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img className="mi-offer-image" src={offer.bannerImageUrl} alt="" height={180} />
                      </div>
                      <VStack gap={1} width="100%">
                        <Text type="supporting">{offer.titleTa}</Text>
                        <Heading level={3}>{offer.title}</Heading>
                        <Text type="body">{offer.description}</Text>
                        <Text type="display-2" weight="bold">{valueLabel(offer)}</Text>
                      </VStack>
                    </VStack>
                  </Card>
                ))}
              </Grid>

              <VStack gap={1}>
                <Text type="supporting">For regular customers</Text>
                <Heading level={2}>Your card pays off.</Heading>
              </VStack>

              {isGuest ? (
                <Section padding={5} className="mi-lock-note">
                  <HStack gap={4} vAlign="center">
                    <VStack gap={1}>
                      <Heading level={3}>{memberOffers.length} member-only offers</Heading>
                      <Text type="body">Shown only to approved regular customers. Ask at the counter.</Text>
                    </VStack>
                    <Button label="Sign in" variant="primary" onClick={() => router.push("/login")} />
                  </HStack>
                </Section>
              ) : (
                <Grid columns={{ minWidth: 280, repeat: "fit" }} gap={3}>
                  {memberOffers.map((offer) => (
                    <Section key={offer.id} padding={5}>
                      <VStack gap={1}>
                        <Text type="supporting">Regulars only</Text>
                        <Heading level={3}>{offer.title}</Heading>
                        <Text type="body">{offer.titleTa}</Text>
                        <Text type="body">{offer.description}</Text>
                        <Text type="display-2" weight="bold">{valueLabel(offer)}</Text>
                      </VStack>
                    </Section>
                  ))}
                </Grid>
              )}
            </>
          )}
        </VStack>
      </Section>
    </Theme>
  );
}

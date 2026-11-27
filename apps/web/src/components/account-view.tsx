"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { VStack, HStack } from "@astryxdesign/core/Layout";
import { Grid } from "@astryxdesign/core/Grid";
import { Section } from "@astryxdesign/core/Section";
import { Text } from "@astryxdesign/core/Text";
import { Heading } from "@astryxdesign/core/Heading";
import { Button } from "@astryxdesign/core/Button";
import { Spinner } from "@astryxdesign/core/Spinner";
import { Divider } from "@astryxdesign/core/Divider";
import { Theme } from "@astryxdesign/core/theme";
import { themes, defaultThemeSlug } from "@/astryx-themes";
import { useSession } from "@/components/session-provider";
import { formatINR } from "@/lib/money";
import { statement } from "@/lib/ledger";
import type { Customer, LedgerEntry, Order } from "@/lib/types";

interface MeResponse {
  session: { role: string; name: string };
  customer: Customer | null;
  balancePaise: number;
  ledger: LedgerEntry[];
  orders: Order[];
}

export function AccountView({ focus = "all" }: { focus?: "all" | "card" }) {
  const { api, role } = useSession();
  const router = useRouter();
  const [data, setData] = useState<MeResponse | null>(null);
  const [state, setState] = useState<"loading" | "ready" | "error">("loading");

  useEffect(() => {
    if (role === "guest") return;
    let live = true;
    api("/me")
      .then((response) => {
        if (!response.ok) throw new Error("me_failed");
        return response.json() as Promise<MeResponse>;
      })
      .then((value) => {
        if (live) {
          setData(value);
          setState("ready");
        }
      })
      .catch(() => {
        if (live) setState("error");
      });
    return () => { live = false; };
  }, [api, role]);

  if (role === "guest") {
    return (
      <Theme theme={themes[defaultThemeSlug]}>
        <Section padding={6}>
          <VStack gap={3} hAlign="center">
            <Heading level={2}>Sign in to see your card</Heading>
            <Text type="body">Your balance and statement are private to you.</Text>
            <Button label="Sign in" variant="primary" onClick={() => router.push("/login")} />
          </VStack>
        </Section>
      </Theme>
    );
  }

  if (state === "loading") {
    return (
      <Theme theme={themes[defaultThemeSlug]}>
        <VStack gap={3} hAlign="center" padding={8}>
          <Spinner />
          <Text type="body">Reading your card…</Text>
        </VStack>
      </Theme>
    );
  }

  if (state === "error" || !data) {
    return (
      <Theme theme={themes[defaultThemeSlug]}>
        <VStack gap={3} hAlign="center" padding={6}>
          <Heading level={2}>We couldn&apos;t load your account</Heading>
          <Text type="body">Check your connection and try again.</Text>
          <Button label="Try again" variant="primary" onClick={() => router.refresh()} />
        </VStack>
      </Theme>
    );
  }

  const lines = statement(data.ledger).slice().reverse();
  const recentOrders = data.orders.slice(0, 6);

  return (
    <Theme theme={themes[defaultThemeSlug]}>
      <VStack gap={8} width="100%">
        <Section padding={6} className="mi-account-card" width="100%">
          <VStack gap={2}>
            <HStack gap={3} vAlign="center">
              <VStack gap={0}>
                <Text type="supporting">Mother India · Privilege card</Text>
                <Heading level={2}>{data.customer?.name ?? data.session.name}</Heading>
              </VStack>
              <Text type="supporting">REGULAR</Text>
            </HStack>
            <Text type="supporting">Outstanding balance</Text>
            <Heading level={1}>{formatINR(data.balancePaise)}</Heading>
            <Grid columns={{ minWidth: 180, repeat: "fit" }} gap={3}>
              <VStack gap={0}>
                <Text type="supporting">Settlement discount</Text>
                <Text type="body">10%</Text>
              </VStack>
              <VStack gap={0}>
                <Text type="supporting">Oldest unpaid</Text>
                <Text type="body">{data.customer?.oldestUnpaidAt ? new Date(data.customer.oldestUnpaidAt).toLocaleDateString("en-IN") : "—"}</Text>
              </VStack>
              <VStack gap={0}>
                <Text type="supporting">Card status</Text>
                <Text type="body">{data.customer?.isActive ? "Active" : "Pending"}</Text>
              </VStack>
            </Grid>
          </VStack>
        </Section>

        {focus === "all" && (
          <>
            <Section padding={0}>
              <VStack gap={3} width="100%">
                <Heading level={2}>Orders</Heading>
                {recentOrders.length === 0 ? (
                  <VStack gap={2}>
                    <Text type="body">No preorders yet. Start one from the counter.</Text>
                    <Button label="Browse the menu" variant="secondary" onClick={() => router.push("/menu")} />
                  </VStack>
                ) : (
                  recentOrders.map((order) => (
                    <HStack key={order.id} gap={3} vAlign="center">
                      <VStack gap={0}>
                        <Text type="body">{order.items.map((item) => item.name).join(", ")}</Text>
                        <Text type="supporting">Collect {new Date(order.pickupAt).toLocaleString("en-IN")}</Text>
                      </VStack>
                      <VStack gap={0}>
                        <Text type="body">{formatINR(order.totalPaise)}</Text>
                        <Text type="supporting">{order.status.toUpperCase()}</Text>
                      </VStack>
                    </HStack>
                  ))
                )}
              </VStack>
            </Section>

            <Section padding={0}>
              <VStack gap={3} width="100%">
                <Heading level={2}>Statement</Heading>
                {lines.length === 0 ? (
                  <Text type="body">Your statement is empty. It fills up as orders are completed.</Text>
                ) : (
                  lines.map((line) => (
                    <VStack key={line.id} gap={0} width="100%" className="mi-account-row">
                      <HStack gap={3} vAlign="center">
                        <VStack gap={0}>
                          <Text type="body">{line.type === "charge" ? "Order charge" : line.type === "settlement" ? "Payment" : "Adjustment"}</Text>
                          <Text type="supporting">{new Date(line.createdAt).toLocaleDateString("en-IN")} · {line.note}</Text>
                        </VStack>
                        <VStack gap={0}>
                          <Text type="body">{line.chargePaise > 0 ? `+ ${formatINR(line.chargePaise)}` : `− ${formatINR(line.paidPaise + line.discountPaise)}`}</Text>
                          <Text type="supporting">Balance {formatINR(line.runningBalancePaise)}</Text>
                        </VStack>
                      </HStack>
                      <Divider />
                    </VStack>
                  ))
                )}
              </VStack>
            </Section>
          </>
        )}

        {focus === "card" && (
          <Section padding={5}>
            <VStack gap={2}>
              <Heading level={2}>How your card works</Heading>
              <Text type="body">Completed preorders are added to your tab — we never edit an entry.</Text>
              <Text type="body">You can pay part or the full balance. Only a full settlement earns 10% off.</Text>
              <Text type="body">Every line stays in your statement with a running balance.</Text>
            </VStack>
          </Section>
        )}
      </VStack>
    </Theme>
  );
}

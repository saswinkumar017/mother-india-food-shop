"use client";

import { useRouter } from "next/navigation";
import { VStack, HStack } from "@astryxdesign/core/Layout";
import { Grid } from "@astryxdesign/core/Grid";
import { Center } from "@astryxdesign/core/Center";
import { Card } from "@astryxdesign/core/Card";
import { Section } from "@astryxdesign/core/Section";
import { Text } from "@astryxdesign/core/Text";
import { Heading } from "@astryxdesign/core/Heading";
import { Button } from "@astryxdesign/core/Button";
import { Spinner } from "@astryxdesign/core/Spinner";
import { Divider } from "@astryxdesign/core/Divider";
import { Theme } from "@astryxdesign/core/theme";
import { themes, defaultThemeSlug } from "@/astryx-themes";
import { useAdminData } from "@/components/admin/use-admin-data";
import { formatINR } from "@/lib/money";
import type { LedgerEntry } from "@/lib/types";

interface DashboardData {
  todayOrders: number;
  todayRevenuePaise: number;
  totalOutstandingPaise: number;
  pendingApprovals: number;
  recentSettlements: LedgerEntry[];
}

export function Dashboard() {
  const router = useRouter();
  const { data, state, reload } = useAdminData<DashboardData>("/admin/dashboard");

  return (
    <Theme theme={themes[defaultThemeSlug]}>
      <VStack gap={5} width="100%" className="mi-admin-stage">
        <HStack gap={3} vAlign="center">
          <Heading level={2}>Today at the counter</Heading>
          <Button label="Refresh" variant="secondary" size="sm" onClick={reload} />
        </HStack>

        {state === "loading" && (
          <Center axis="both" padding={8}>
            <Spinner />
          </Center>
        )}

        {state === "error" && (
          <Section padding={6}>
            <VStack gap={3}>
              <Text type="body">The dashboard could not be loaded.</Text>
              <Button label="Try again" variant="primary" onClick={reload} />
            </VStack>
          </Section>
        )}

        {state === "ready" && data && (
          <>
            <Grid columns={{ minWidth: 220, repeat: "fit" }} gap={3}>
              {[
                { label: "Orders today", value: String(data.todayOrders), hint: "placed so far" },
                { label: "Today's revenue", value: formatINR(data.todayRevenuePaise), hint: "completed orders" },
                { label: "Outstanding", value: formatINR(data.totalOutstandingPaise), hint: "across all regulars" },
                { label: "Pending approvals", value: String(data.pendingApprovals), hint: "waiting at the counter" },
              ].map((card) => (
                <Card key={card.label} padding={6} width="100%">
                  <VStack gap={1}>
                    <Text type="supporting" color="secondary">{card.label}</Text>
                    <Text type="display-2" weight="bold">{card.value}</Text>
                    <Text type="supporting" color="secondary">{card.hint}</Text>
                  </VStack>
                </Card>
              ))}
            </Grid>

            <Section padding={0}>
              <VStack gap={3} width="100%">
                <Heading level={3}>Recent settlements</Heading>
                {data.recentSettlements.length === 0 ? (
                  <Text type="body" color="secondary">No settlements yet. Cleared cards appear here.</Text>
                ) : (
                  <VStack gap={0} width="100%">
                    {data.recentSettlements.map((entry) => (
                      <VStack key={entry.id} gap={0} width="100%">
                        <HStack gap={3} vAlign="center">
                          <Text type="body" color="secondary">{new Date(entry.createdAt).toLocaleString("en-IN")}</Text>
                          <Text type="body" weight="bold">{formatINR(entry.paidPaise)}</Text>
                        </HStack>
                        <Divider />
                      </VStack>
                    ))}
                  </VStack>
                )}
              </VStack>
            </Section>

            <HStack gap={3}>
              <Button label="Work the order queue" variant="primary" onClick={() => router.push("/admin/orders")} />
              <Button label="Record a settlement" variant="secondary" onClick={() => router.push("/admin/settlements")} />
            </HStack>
          </>
        )}
      </VStack>
    </Theme>
  );
}

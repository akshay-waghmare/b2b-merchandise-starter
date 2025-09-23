import { ExecArgs } from "@medusajs/framework/types"
import { ContainerRegistrationKeys, Modules } from "@medusajs/framework/utils"
import { createTaxRegionsWorkflow } from "@medusajs/core-flows"

/*
  Usage:
    yarn tax:add              # adds US by default
    COUNTRIES=us,de yarn tax:add  # comma-separated iso2
*/

export default async function addTaxRegions({ container }: ExecArgs) {
  const logger = container.resolve(ContainerRegistrationKeys.LOGGER)
  const taxModule = container.resolve(Modules.TAX)

  const envList = (process.env.COUNTRIES || "us")
    .split(",")
    .map((c) => c.trim().toLowerCase())
    .filter(Boolean)

  const existing = await taxModule.listTaxRegions({
    country_code: envList,
  })
  const existingSet = new Set(existing.map((t: any) => (t as any).country_code))

  const toCreate = envList.filter((c) => !existingSet.has(c))

  if (!toCreate.length) {
    logger.info(`No new tax regions to create. Existing: ${Array.from(existingSet).join(", ")}`)
    return
  }

  logger.info(`Creating tax regions for: ${toCreate.join(", ")}`)
  await createTaxRegionsWorkflow(container).run({
    input: toCreate.map((country_code) => ({ country_code })),
  })
  logger.info("Finished creating tax regions.")
}

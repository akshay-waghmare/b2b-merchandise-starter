import { ExecArgs } from "@medusajs/framework/types"
import { ContainerRegistrationKeys, Modules } from "@medusajs/framework/utils"

/*
  Ensures all Tax Regions have a provider assigned by setting the built-in
  system provider (id: "tp_system") when missing.
*/
export default async function fixTaxProviders({ container }: ExecArgs) {
  const logger = container.resolve(ContainerRegistrationKeys.LOGGER)
  const tax = container.resolve(Modules.TAX)

  const regions = await tax.listTaxRegions()
  const missing = regions.filter((r: any) => !r.provider_id)

  if (!missing.length) {
    logger.info("All tax regions already have providers.")
    return
  }

  logger.info(`Assigning system tax provider to ${missing.length} tax region(s).`)

  // If the service supports batch update, use it; otherwise update individually
  for (const r of missing) {
    await tax.updateTaxRegions([{ id: (r as any).id, provider_id: "tp_system" }])
  }

  logger.info("Finished assigning system tax provider.")
}

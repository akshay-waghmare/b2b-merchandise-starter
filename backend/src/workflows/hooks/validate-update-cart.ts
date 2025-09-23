import { ContainerRegistrationKeys } from "@medusajs/framework/utils";
import { StepResponse } from "@medusajs/framework/workflows-sdk";
import { updateCartWorkflow } from "@medusajs/medusa/core-flows";
import { getCartApprovalStatus } from "../../utils/get-cart-approval-status";

const approvalsEnabled = process.env.APPROVALS_ENABLED !== "false";

if (approvalsEnabled) {
  updateCartWorkflow.hooks.validate(async ({ cart }, { container }) => {
    const query = container.resolve(ContainerRegistrationKeys.QUERY);

    const {
      data: [queryCart],
    } = await query.graph({
      entity: "cart",
      fields: ["approvals.*"],
      filters: {
        id: cart.id,
      },
    });

    const { isPendingApproval } = getCartApprovalStatus(queryCart);

    if (isPendingApproval) {
      throw new Error("Cart is pending approval");
    }

    return new StepResponse(undefined, null);
  });
}

import { completeCartWorkflow } from "@medusajs/core-flows";
import { StepResponse } from "@medusajs/framework/workflows-sdk";
import { ContainerRegistrationKeys } from "@medusajs/framework/utils";
import { getCartApprovalStatus } from "../../utils/get-cart-approval-status";
import { checkSpendingLimit } from "../../utils/check-spending-limit";
import { HttpTypes } from "@medusajs/framework/types";

const approvalsEnabled = process.env.APPROVALS_ENABLED !== "false";
const spendingLimitEnabled = process.env.SPENDING_LIMIT_ENABLED !== "false";

completeCartWorkflow.hooks.validate(async ({ cart }, { container }) => {
  const query = container.resolve(ContainerRegistrationKeys.QUERY);

  const {
    data: [queryCart],
  } = await query.graph({
    entity: "cart",
    fields: ["approvals.*", "customer_id", "total"],
    filters: {
      id: cart.id,
    },
  });

  // Check if cart is pending approval
  if (approvalsEnabled) {
    const { isPendingApproval } = getCartApprovalStatus(queryCart);
    if (isPendingApproval) {
      throw new Error("Cart is pending approval");
    }
  }

  // Check if spending limit will be exceeded
  if (spendingLimitEnabled && queryCart.customer_id) {
    const {
      data: [customer],
    } = await query.graph({
      entity: "customer",
      fields: ["employee.spending_limit"],
      filters: {
        id: queryCart.customer_id,
      },
    });

    if (customer.employee?.spending_limit) {
      const spendLimitExceeded = checkSpendingLimit(
        queryCart as any,
        customer as any
      );

      if (spendLimitExceeded) {
        throw new Error("Cart total exceeds spending limit");
      }
    }
  }

  return new StepResponse(undefined, null);
});

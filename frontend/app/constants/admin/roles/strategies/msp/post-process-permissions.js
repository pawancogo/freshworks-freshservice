import { postProcessAdminConditionalPermissions } from "./post-process-permissions/admin";
import { postProcessTicketsConditionalPermissions } from "./post-process-permissions/tickets";
import { postProcessReportsConditionalPermissions } from "./post-process-permissions/reports";

const postProcessMspPermissions = {
	admin: postProcessAdminConditionalPermissions,
	tickets: postProcessTicketsConditionalPermissions,
	reports: postProcessReportsConditionalPermissions
};

export {
	postProcessMspPermissions
}

import { postProcessItsmPermissions } from "./itsm/post-process-permissions";
import { postProcessMspPermissions } from "./msp/post-process-permissions";

const postProcessPermissions = {
	itsm: postProcessItsmPermissions,
	msp: postProcessMspPermissions
};

export {
	postProcessPermissions
}

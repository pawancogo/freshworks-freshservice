import { ADMIN } from "./permissions/admin";
import { TICKET } from "./permissions/tickets";
import { PROBLEM } from "./permissions/problems";
import { CHANGE } from "./permissions/changes";
import { RELEASE } from "./permissions/releases";
import { TIME_ENTRIES } from "./permissions/time-entries";
import { FREDDY_AI } from "./permissions/freddy-ai";
import { ALERT } from "./permissions/alerts";
import { ONCALL_SCHEDULE } from "./permissions/oncall-schedule";
import { CMDB } from "./permissions/cmdb-assets";
import { ADM_BSM } from "./permissions/adm-bsm";
import { CONTRACT } from "./permissions/contracts";
import { PROJECT } from "./permissions/projects";
import { ONBOARDING_REQUESTS } from "./permissions/onboarding-requests";
import { OFFBOARDING_REQUESTS } from "./permissions/offboarding-requests";
import { FR_PM } from "./permissions/frprojects";
import { WORKLOAD } from "./permissions/workload-managements";
import { ANNOUNCEMENT } from "./permissions/announcements";
import { SOLUTION } from "./permissions/solutions";
import { PURCHASE_ORDER } from "./permissions/orders";
import { REPORT } from "./permissions/reports";
import { EMPLOYEE_JOURNEYS } from "./permissions/employee-journeys";
import { CHECKLIST } from "./permissions/checklist";

const PERMISSIONS = {
	admin: ADMIN,
	tickets: TICKET,
	problems: PROBLEM,
	changes: CHANGE,
	releases: RELEASE,
	time_entries: TIME_ENTRIES,
	freddy_ai: FREDDY_AI,
	alerts: ALERT,
	oncall_schedule: ONCALL_SCHEDULE,
	cmdb_assets: CMDB,
	adm_bsm: ADM_BSM,
	contracts: CONTRACT,
	orders: PURCHASE_ORDER,
	onboarding_requests: ONBOARDING_REQUESTS,
	offboarding_requests: OFFBOARDING_REQUESTS,
	employee_journeys: EMPLOYEE_JOURNEYS,
	projects: PROJECT,
	frprojects: FR_PM,
	workload_management: WORKLOAD,
	announcements: ANNOUNCEMENT,
	solutions: SOLUTION,
	reports: REPORT,
	checklist: CHECKLIST
};

export {
	PERMISSIONS
}

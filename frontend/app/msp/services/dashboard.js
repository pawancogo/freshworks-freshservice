import Dashboard from 'freshservice/services/dashboard';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
export default class DashboardService extends Dashboard {
    @extendForMSP(EXTENSION_TYPE.CHILD)
    includeGlobalWorkspaceInPrivilegedWorkspaces = true;
}

import alertRoutes from './alerts';
import monitoringToolRoutes from './monitoring-tools';
import alertRules from './alert-rules';

export default function amsRoutes(server) {
	alertRoutes(server);
	monitoringToolRoutes(server);
	alertRules(server);
}

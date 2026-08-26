import { Factory, trait } from "ember-cli-mirage";
import faker from "faker";

const ALERT_DEFAULT_VIEWS = ["unresolved", "all_alerts", "critical_error", "unacknowledged"];
const randomAlertView = faker.random.arrayElement(ALERT_DEFAULT_VIEWS);

export default Factory.extend({

	id() {
		return randomAlertView;
	},
	default() {
		return ALERT_DEFAULT_VIEWS.includes(randomAlertView);
	},
	name() {
		return randomAlertView;
	},
	order_by() {
		return "updated_at"
	},
	order_type() {
		return "desc"
	},
	query_hash() {
		return []
	},

	isCustomView: trait({
		id(i) {
			return ++i;
		}
	})
})

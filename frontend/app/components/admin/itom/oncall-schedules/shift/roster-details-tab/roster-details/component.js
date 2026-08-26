import Component from '@glimmer/component';
import { ROSTER_TYPE_MAP } from 'freshservice/constants/admin/itom/shift';

export default class OncallScheduleRosterDetailsComponent extends Component {
	
	get isPrimaryRoster() {
		return this.args.rosterModel.rosterType === ROSTER_TYPE_MAP[0];
	}
}
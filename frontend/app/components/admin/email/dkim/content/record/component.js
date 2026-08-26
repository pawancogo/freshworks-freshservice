import Component from "@glimmer/component";

import { DKIM_STATUSES } from 'freshservice/constants/admin/email/dkim';

export default class AdminEmailDkimContentRecordComponent extends Component {
	UNVERIFIED_STATE = DKIM_STATUSES.UNVERIFIED_STATE;
}

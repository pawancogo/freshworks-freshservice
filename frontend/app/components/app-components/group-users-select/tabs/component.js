import Component from '@glimmer/component';
import { reads } from "macro-decorators";
export default class GroupUsersTab extends Component {

	@reads("args.select.results") options;
}

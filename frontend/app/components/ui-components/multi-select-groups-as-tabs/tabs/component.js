import Component from '@glimmer/component';
import { reads } from "macro-decorators";

export default class MultiSelectGroupsAsTabTabs extends Component {

	@reads("args.select.results") options;
}

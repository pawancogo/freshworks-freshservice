import Component from "@glimmer/component";
import { A, isArray } from '@ember/array';

export default class UITimelineListComponent extends Component {

  get description() {
    return isArray(this.args.content) ? this.args.content : A([this.args.content]);
  }
}

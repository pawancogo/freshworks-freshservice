import Component from '@glimmer/component';

export default class DisruptionListComponent extends Component {
  get endIndex() {
    // If @count is 0, null, or undefined → use full length
    return this.args.count || this.args.disruptions.length;
  }

  get visibleDisruptions() {
    return this.args.disruptions.slice(0, this.endIndex);
  }
}
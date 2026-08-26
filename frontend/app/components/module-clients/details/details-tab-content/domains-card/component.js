import Component from '@glimmer/component';

export default class DomainsCardComponent extends Component {
  get emailDomains() {
    return this.args.model?.domain || [];
  }
}
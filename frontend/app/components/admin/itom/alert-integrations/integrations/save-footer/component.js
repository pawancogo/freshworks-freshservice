import Component from '@glimmer/component';

export default class ManageIntegrationsSaveFooter extends Component {

  get nextButtonLabel() {
    return this.args.nextButtonLabelKey ? this.args.nextButtonLabelKey : 'fs.common.next';
  }
}

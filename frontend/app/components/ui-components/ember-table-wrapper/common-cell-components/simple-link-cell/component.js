import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { loc } from '@ember/string';

export default class SimpleLinkCellComponent extends Component {
  @reads('args.options.config') config;
  @reads('args.row') row;
  @reads('args.value') linkText;

  get url() {
    return loc(this.config.showPageUrl, [this.row.id]);
  }
}

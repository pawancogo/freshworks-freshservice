import Component from '@glimmer/component';
import decodeHTMLEntities from 'freshservice/utils/decode-html-entities';

export default class DescriptionCell extends Component {
  get text() {
    return decodeHTMLEntities(this.args.value);
  }
}

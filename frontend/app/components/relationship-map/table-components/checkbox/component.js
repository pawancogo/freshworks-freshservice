import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class Checkbox extends Component {

  @action
  selectRow(event) {
    let row = this.args.row;

    if(event.type == 'keyup' && event.keyCode !== 13) {
      return;
    }

    row.set('errors', false);
    this.args.tableActions.selectRow(row);
  }
}
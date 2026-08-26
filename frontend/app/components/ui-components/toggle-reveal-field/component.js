import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';

export default class ToggleRevealFieldComponent extends Component {
  @tracked toggleState = false;

  @reads('args.model') model;
  @reads('args.schema.fieldOptions.propertyPath') propertyPath;

  constructor() {
    super(...arguments);
    this.toggleState = !!this.model.get(this.propertyPath);
  }
  
  @action 
  toggle(e){
    e.preventDefault();
    this.toggleState = !this.toggleState;
  }
}

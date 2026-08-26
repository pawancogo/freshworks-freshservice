import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class IncrementDecrementCounterComponent extends Component {
  @service('portal-builder') builder;

  @tracked numericValue = this.args.numericValue || 0;
  propertyName = this.args.propertyName;
  minValue = this.args.minValue;

  @action 
  decrease(){
    this.numericValue = parseInt(this.numericValue);
    this.numericValue -= 1;
    this.args.onUpdate(this.propertyName, this.numericValue)
  }

  @action
  increase(){
    this.numericValue = parseInt(this.numericValue);
    this.numericValue += 1;
    this.args.onUpdate(this.propertyName, this.numericValue)
  }

  @action 
  onUpdate(){
    let numValue = parseInt(event.target.value);
    this.numericValue = (numValue >= this.minValue) ?  numValue : this.minValue
    this.args.onUpdate(this.propertyName, this.numericValue)
  }

  @action 
  updateCounter(){
    this.numericValue = this.args.numericValue;
  }
}
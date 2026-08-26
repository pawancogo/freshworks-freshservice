import Ember from 'ember';

export default function htmlEscape(string) {
  return Ember.Handlebars.Utils.escapeExpression(string);
}

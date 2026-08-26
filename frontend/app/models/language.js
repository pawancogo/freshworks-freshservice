import Model, { attr } from '@ember-data/model';

export default class LanguageModel extends Model {
    @attr("string") value;
    @attr("boolean") primary;
}

import { ActiveModelSerializer } from 'ember-cli-mirage';

const include = ['service'];
const embed = true;

export default ActiveModelSerializer.extend({
  include,
  embed
});
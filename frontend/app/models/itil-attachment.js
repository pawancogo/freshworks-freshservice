import DS from 'ember-data';
import Attachment from './attachment';
const { attr } = DS;

export default Attachment.extend({
//This model will be used in purchase order and contracts module
canonicalUrl: attr('string')
});

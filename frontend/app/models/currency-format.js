import DS from 'ember-data';

const { Model,attr } = DS;

export default Model.extend({
    countryName: attr('string'),
    countryCode: attr('string'),
    currencySeparator: attr('string'),
    continentCode: attr('string')
});

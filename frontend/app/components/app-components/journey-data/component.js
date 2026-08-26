import Component from '@glimmer/component';
import { camelize } from '@ember/string';
import { reads } from 'macro-decorators';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
import htmlSanitize from 'freshservice/utils/html-sanitize';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';

const LOOKUP_FIELD_TYPES = [INPUT_TYPE_MAP.lookup_bigint, INPUT_TYPE_MAP.multi_lookup];
const FULL_WIDTH_FIELDS = [INPUT_TYPE_MAP.file, INPUT_TYPE_MAP.paragraph];

export default class AppComponentsJourneyDataComponent extends Component {
  @reads('args.journeyData') journeyData;
  @reads('args.isJourneyDataLoading') isJourneyDataLoading;

  get fieldsData() {
    return this.journeyData?.map((field) => {
      const { field_type: fieldType, field_value: fieldValue } = field;

      if (fieldType === INPUT_TYPE_MAP.file) {
        field['attachments'] = fieldValue?.map((attachment) => this.camelizeKeys(attachment));
      } else {
        field.field_value = this.formatFieldValue(fieldType, fieldValue) || fieldValue;
      }

      field.isFullWidthField = FULL_WIDTH_FIELDS.includes(fieldType);

      return field;
    });
  }

  formatFieldValue(fieldType, fieldValue) {
    if (fieldType == INPUT_TYPE_MAP.url) {
      return htmlSanitize(fieldValue, { noTags: true });
    } else if (!LOOKUP_FIELD_TYPES.includes(fieldType)) {
      return this.formatNonLookupFieldValue(fieldValue);
    }
  }

  formatNonLookupFieldValue(fieldValue) {
    if (typeof fieldValue === 'string') {
      return unEscapeSpecialChars(fieldValue);
    } else if (Array.isArray(fieldValue)) {
      return fieldValue?.map(unEscapeSpecialChars)?.join(', ');
    }
    return fieldValue;
  }

  camelizeKeys(object) {
    return Object.keys(object).reduce((acc, key) => {
      acc[camelize(key)] = object[key];
      return acc;
    }, {});
  }
}

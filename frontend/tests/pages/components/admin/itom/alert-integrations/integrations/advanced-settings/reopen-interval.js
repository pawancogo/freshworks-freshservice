import {
  create,
  fillable
} from 'ember-cli-page-object';


const SELECTORS ={
  REOPEN_INTERVAL_TYPE_DROPDOWN: '.re-open-interval-choice',
  ERROR_MSG:'.form-field--errors',
  REOPEN_INTERVAL_INPUT:"[data-test-id='reopen-interval-input'] input"
}
export default create({
  reOpenIntervalDropdown:{
    scope: SELECTORS.REOPEN_INTERVAL_TYPE_DROPDOWN
  },
  errorMsg: {
    scope: SELECTORS.ERROR_MSG,
  },
  fillReOpenInterval: fillable(SELECTORS.REOPEN_INTERVAL_INPUT)
});

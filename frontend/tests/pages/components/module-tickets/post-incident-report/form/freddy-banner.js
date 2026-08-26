import { create } from 'ember-cli-page-object';

export default create({
  scope: '.freddy-state-container',
  generateBtn: {
    scope: '[data-test-id="freddy-generate-btn"]'
  },
  inprogressContainer: {
    scope: '.inprogress-state'
  }
});
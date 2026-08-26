import ModalDialog from 'ember-modal-dialog/components/modal-dialog';

export default ModalDialog.extend({
  didInsertElement() {
    this._super(...arguments);
    // class addition to restrict background scroll
    document.getElementsByTagName('body')[0].classList.add('ember-modal-open');
  },

  willDestroyElement() {
    this._super(...arguments);
    document.getElementsByTagName('body')[0].classList.remove('ember-modal-open');
  }
});

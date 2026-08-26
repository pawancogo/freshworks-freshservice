import Component from '@ember/component';

export default Component.extend({
  classNames: ['page-layout__page-wrapper'],

  actions: {
    updateStickyState(state) {
      // using set causes double re-render issue
      state && state.isSticky ? this.element.classList.add('is-sticky') : this.element.classList.remove('is-sticky');
    }
  }
});

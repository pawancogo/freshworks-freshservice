import Component from '@ember/component';
import { get, set, setProperties } from '@ember/object';
import { later, cancel } from '@ember/runloop';

export default Component.extend({
  iframeRetryCount: 0,
  iframeMaxRetry: 5,

  classNames: ['doc-viewer'],

  didReceiveAttrs(){
    this._super(...arguments);
    get(this, 'iframeReloadLater') && cancel(get(this, 'iframeReloadLater'));
    setProperties(this, {
      iframeLoaded: false,
      iframeRetryCount: 0
    });
    this.scheduleReloadIframe();
  },

  scheduleReloadIframe(){
    let iframeReloadLater = later(() => {
      this.reloadIFrame();
    }, 4000);
    set(this, 'iframeReloadLater', iframeReloadLater);
  },

  willDestroyElement() {
    this._super(...arguments);
    cancel(get(this, 'iframeReloadLater'));
  },

  reloadIFrame() {
    let iframeRetryCount = get(this, 'iframeRetryCount');
    let iframeMaxRetry = get(this, 'iframeMaxRetry');
    if ((iframeRetryCount < iframeMaxRetry) && !get(this, 'iframeLoaded')) {
      set(this, 'iframeRetryCount', iframeRetryCount + 1);
      let iframeEle = this.element.querySelector('iframe');
      // eslint-disable-next-line no-self-assign
      iframeEle.src = iframeEle.src;
      this.scheduleReloadIframe();
    }
  },

  actions: {
    iframeOnload() {
      set(this, 'iframeLoaded', true);
    }
  }
});

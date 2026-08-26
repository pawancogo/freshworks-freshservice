import sinon from 'sinon';

let sinonSanbox = null;

const getSinonContext = () => {
  return sinonSanbox;
};

const setSinonContext = (newSinonSanbox) => {
  sinonSanbox = newSinonSanbox;
};

const setupSinonSandbox = (hooks, config = {}) => {
  hooks.beforeEach(function() {
    let newSinonSanbox = sinon.createSandbox(config);
    setSinonContext(newSinonSanbox);
  });

  hooks.afterEach(function() {
    sinonSanbox.restore();
  });
};

export {
  getSinonContext,
  setSinonContext,
  setupSinonSandbox
};

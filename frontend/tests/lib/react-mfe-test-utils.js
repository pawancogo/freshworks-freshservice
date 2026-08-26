import { settled } from '@ember/test-helpers';
import {
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
/**
 * Simulates the mounting lifecycle of a React Micro Frontend (MFE)
 * by dispatching the same events the real app would expect.
 * 
 * Used in tests where React MFE is embedded within Ember via a selector ID.
 *
 * @param {string} selectorId - The DOM selector ID where the MFE should be mounted (e.g. "template-picker-panel").
 * @returns {Promise<MessageChannel>} - A MessageChannel instance used to simulate bi-directional communication.
 */
export async function mountReactComponentForSelector(selectorId) {
  // Create a message channel to simulate MFE/host communication
  const channel = new MessageChannel();

  // Simulate the host dispatching an init event to trigger MFE mounting
  window.dispatchEvent(new MessageEvent('message', {
    data: {
      type: 'fs-react-mfe-host-main-init', // Custom event type used by MFE system
      domElementSelectorId: `#${selectorId}`, // Selector where the component should mount
    },
    ports: [channel.port2], // Pass one end of the channel to the MFE
  }));

  // Simulate a response back from the MFE saying it has successfully mounted
  channel.port1.postMessage({
    action: 'componentMounted',
    payload: {
      message: 'Component Mounted',
      domElementSelectorId: `#${selectorId}`,
    },
  });

  // Ensure all Ember async tasks and rendering have settled before continuing
  await settled();

  // Return the channel in case the test needs to simulate more messages
  return channel;
}

/**
 * A test utility class that stubs all global behaviors required to simulate
 * loading a React Micro Frontend (MFE) inside an Ember test environment.
 *
 * Usage:
 *   let reactComponentStub = new StubReactComponent();
 *
 * Captures props passed to the component, and stubs dynamic imports,
 * eval-based module loading, and module federation behavior.
 */
export class StubReactComponent {
  constructor() {
    this.sinon = getSinonContext();
    this.stub = this.sinon.stub();

    // Stub global eval to intercept dynamic imports
    this.evalStub = this.sinon.stub(window, 'eval');

    // Simulate @react-refresh global hook
    this.reactRefreshStub = {
      default: {
        injectIntoGlobalHook: this.stub,
      },
    };

    // Capture props passed to the React component
    this.capturedProps = null;

    // Create the component mock
    const getComponentMock = () => ({
      default: ({ props }) => {
        this.capturedProps = props;
      },
    });

    // Stub remoteEntry module federation interface
    this.remoteEntryStub = {
      get: this.sinon.stub().callsFake((path) => {
        if (path === './renderComponent') {
          return Promise.resolve(getComponentMock);
        }
        if (path === './unmountReact') {
          return Promise.resolve(() => {});
        }
        return Promise.resolve({});
      }),
      init: this.sinon.stub().resolves(),
    };

    // Route intercepted eval imports
    this.evalStub.callsFake((args) => {
      if (args.includes('remoteEntry')) {
        return Promise.resolve(this.remoteEntryStub);
      }
      if (args.includes('@react-refresh')) {
        return Promise.resolve(this.reactRefreshStub);
      }
    });
  }

  /**
   * Call this in `afterEach()` if you want to restore the eval stub manually.
   */
  restore() {
    this.evalStub.restore();
  }
}
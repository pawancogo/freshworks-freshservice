import { getSinonContext } from './sinon-context';
import { getContext } from '@ember/test-helpers';

const spyFlashMessage = (flashType = 'success') => {
  let flashMessages = getContext().owner.lookup('service:flash-messages');
  return getSinonContext().spy(flashMessages, flashType);
};

export default spyFlashMessage;

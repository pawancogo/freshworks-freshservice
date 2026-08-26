export function initialize( application ) {
  application.inject('route', 'flash-messages', 'service:flash-messages');
}

export default {
  initialize
};

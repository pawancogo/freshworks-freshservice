import { getContext } from '@ember/test-helpers';
import NativeIntegrationService from 'freshservice/services/native-integration';


export const stubNativeService = (apps) => {
  let context = getContext();
  let { owner } = context;

  class MockNative extends NativeIntegrationService {
      installedApps = apps
  }
  owner.unregister('service:native-integration');
  owner.register("service:native-integration", MockNative);
};

import { hbs } from "ember-cli-htmlbars";

export default {
  title: "app-components/phone-call-details",
  component: "AppComponentsPhoneCallDetails",
  parameters: {
    docs: {
      description: {
        component: 'This component is used to show the phone call details'
      }
    }
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
        {{#if this.translationsLoaded }}
            <AppComponents::PhoneCallDetails
                @phoneCallData={{this.phoneCallData}}
                @source={{this.source}}
            />
        {{/if}}
        `,

      context: {
        ...args,
        loadTranslations: loadTranslations(),
      },
    };
  },

  name: "Default",

  argTypes: {
    source: {
      description:
        "The origin of the phone call, such as the caller's phone number or contact name.",

      type: {
        name: "string",
      },
    },

    phoneCallData: {
      description:
        "An object containing detailed information about the phone call, including duration, from, to, and etc...",

      type: {
        name: "object",
      },
    },
  },

  args: {
    source: "conversation-card",

    phoneCallData: {
      type: "abandoned",
      transcription_status: "completed",
      transcription: "This is a transcription.",
      call_id: "12345",
      recording_status: "completed",
      duration: "30:20",
      from: "+919100373829",
      to: "+919908933701",
      consumedDuration: "05:23",
      totalDuration: "15:45",
    },
  },
};

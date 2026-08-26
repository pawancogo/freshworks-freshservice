import { hbs } from "ember-cli-htmlbars";

export default {
  title: "ui-components/audio-recording",
  component: "UiComponentsAudioRecording",
  parameters: {
    docs: {
      description: {
        component: 'This component is used to play audio files.'
      }
    }
  }
};

export const Default = {
  render: (args, { globals: { loadTranslations } }) => {
    return {
      template: hbs`
            {{#if this.translationsLoaded }}
            <UiComponents::AudioRecording
                @isFreshCallerRecording	= {{this.isFreshCallerRecording}}
                @fcCallId =	{{this.fcCallId}}
                @recordingStatus = {{this.recordingStatus}}
                @url = {{this.url}}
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
    isFreshCallerRecording: {
      description: "Indicates whether the recording is from FreshCaller.",

      type: {
        name: "boolean",
      },
    },

    fcCallId: {
      description: "Unique identifier for the FreshCaller call.",

      type: {
        name: "string",
      },
    },

    recordingStatus: {
      description:
        'Current status of the recording (e.g., "completed", "in-progress").',

      type: {
        name: "string",
      },
    },

    url: {
      description: "URL of the audio recording file.",

      type: {
        name: "string",
      },
    },
  },

  args: {
    isFreshCallerRecording: false,
    fcCallId: "12345",
    recordingStatus: "completed",
    url: "https://freetestdata.com/wp-content/uploads/2021/09/Free_Test_Data_100KB_MP3.mp3",
  },
};

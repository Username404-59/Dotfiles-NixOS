{ nixtamal, isLaptop, pkgs, functions, ... }:

let
  nixcord = import nixtamal.nixcord { nixpkgs = nixtamal.nixpkgs; };
in
{
  imports = [ nixcord.homeModules.nixcord ];

  programs.nixcord = {
    enable = true;
    discord.phoenix = {
      enable = true;
      clientMod = "sunbird"; # TODO Switch to Equicord-2 once it works better
    };

    quickCss = builtins.readFile ./discord_css/myClearVisionV7.css;
    config = {
      useQuickCss = true;
      frameless = true;
      transparent = true;
      disableMinSize = true;

      plugins.sunbird = { # TODO Remove (see previous TODO)
        fakenitro.enable = true;
        blur-nsfw.enable = true;
      };

      plugins.equicordPhoenix = {
        crashHandler.enable = true;
        fakeNitro.enable = true; noNitroUpsell.enable = true;
        disableCallIdle.enable = true;
        fixImagesQuality.enable = true;
        betterYouTubeEmbeds.enable = true;
        pictureInPicture.enable = true;
        gifPaste.enable = true;
        gifProviderSwitcher.enable = true;
        clipUpload.enable = true;
        clipsEnhancements.enable = true;
        newPluginsManager.enable = true;
        questify = {
          enable = true;
          resumeInterruptedQuests = true;
          notifyOnNewQuests = false;
        };
        dragFavoriteEmotes.enable = true;
        downloadAllAttachments.enable = true;
        directFileDownload.enable = true;
        fullVcpfp.enable = true;
        gitHubRepos.enable = true;
        homeTyping.enable = true;
        noPushToTalk.enable = true;
        volumeBooster.enable = true;
        voiceRejoin.enable = true;
        showHiddenChannels.enable = true;
        streamingCodecDisabler = {
          enable = true;
          # Disable everything except av1
          disableAv1Codec = false;
          disableH265Codec = true;
          disableH264Codec = true;
          disableVp8Codec = true;
          disableVp9Codec = true;
        };
        biggerStreamPreview.enable = true;
        typingIndicator.enable = true; typingTweaks.enable = true;
        unitConverter = {
          enable = true;
          myUnits = "metric";
        };
        whosWatching.enable = true;
        whoReacted.enable = true;
        relationshipNotifier = {
          enable = true;
          notices = true;
        };
        notificationTitle.enable = true;
        voiceMessages.enable = true;
        voiceMessageTranscriber.enable = true;
        messageLogger = { # Needed by enhanced plugin
          enable = true;
          collapseDeleted = true;
          ignoreBots = true;
          ignoreSelf = true;
        };
        messageLoggerEnhanced.enable = true;
        blurNsfw.enable = true;
        alwaysAnimate.enable = !isLaptop;
        betterActivities.enable = true;
        betterPollDetails.enable = true;
        normalizeMessageLinks.enable = true;
        messageLinkEmbeds.enable = true;
        validUser.enable = true;
        validReply.enable = true;
        reactionTimestamps.enable = true;
        splitLargeMessages.enable = true;
        silentMessageToggle.enable = true;
        timezones = {
          enable = true;
          twentyFourHourFormat = true;
          askedTimezone = true;
        };
      };
    };
  };
}

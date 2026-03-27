##############################################################################
#  MODULE : invite_mystere_device
#  Rôle   : Téléporte l'Invité Mystère vers la faille et l'assigne à
#           son équipe dès que le bon code PIN est saisi.
#  Dépend de : team_manager_device  (via @editable TeamManager)
##############################################################################

using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/UI }
using { /Fortnite.com/UI }

invite_mystere_device := class(creative_device):

    # ── Références éditeur ───────────────────────────────────────────────────
    @editable
    FailleTeleportation : teleporter_device = teleporter_device{}
    # Téléporter de destination (faille vers la zone Invité Mystère)

    @editable
    EquipeInviteMystere : team_collection_device = team_collection_device{}

    @editable
    TeamManager : team_manager_device = team_manager_device{}
    # Connecter au device team_manager_device placé dans le niveau

    # ── Lifecycle ────────────────────────────────────────────────────────────
    OnBegin<override>()<suspends> : void = return

    # ── API publique ─────────────────────────────────────────────────────────

    # Appelé par digicode_device quand le code Invité Mystère est validé.
    # Ferme toute UI résiduelle, assigne l'équipe et téléporte.
    ActiverPourJoueur<public>(Player : player)<suspends> : void =
        # 1. Supprimer toutes les UI de ce joueur (menu + digicode)
        if (PlayerUI := GetPlayerUI[Player]):
            PlayerUI.RemoveAllWidgets()

        # 2. Assigner l'équipe Invité Mystère
        TeamManager.AssignerInviteMystere(Player)

        # 3. Téléporter vers la faille configurée
        FailleTeleportation.Teleport(Player)

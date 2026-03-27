##############################################################################
#  MODULE : team_manager_device
#  Rôle   : Centralise tous les changements d'équipe.
#           Référencer ce device via @editable dans chaque autre device.
#  Dépend de : aucun autre module custom
##############################################################################

using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }

team_manager_device := class(creative_device):

    # ── Équipes configurables depuis l'éditeur UEFN ─────────────────────────
    @editable
    EquipeJoueur : team_collection_device = team_collection_device{}       # Equipe 2 – Joueur solo

    @editable
    EquipeControlleur : team_collection_device = team_collection_device{}  # Equipe 3 – Contrôleur

    @editable
    EquipeTraqueur : team_collection_device = team_collection_device{}     # Equipe 4 – Traqueur

    @editable
    EquipeInviteMystere : team_collection_device = team_collection_device{} # Equipe 5 – Invité Mystère

    @editable
    EquipeGroupe : team_collection_device = team_collection_device{}       # Equipe 6 – Groupe de 2 Joueurs

    # ── Lifecycle ────────────────────────────────────────────────────────────
    OnBegin<override>()<suspends> : void = return

    # ── API publique ─────────────────────────────────────────────────────────

    # Assigne un agent à n'importe quelle équipe (usage générique)
    AssignerEquipe<public>(A : agent, Equipe : team_collection_device) : void =
        Equipe.AddToTeam(A)

    AssignerJoueur<public>(A : agent) : void =
        EquipeJoueur.AddToTeam(A)

    AssignerControlleur<public>(A : agent) : void =
        EquipeControlleur.AddToTeam(A)

    AssignerTraqueur<public>(A : agent) : void =
        EquipeTraqueur.AddToTeam(A)

    AssignerInviteMystere<public>(A : agent) : void =
        EquipeInviteMystere.AddToTeam(A)

    AssignerGroupe<public>(A : agent) : void =
        EquipeGroupe.AddToTeam(A)

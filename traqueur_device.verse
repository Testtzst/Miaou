##############################################################################
#  MODULE : traqueur_device
#  Rôle   : Affiche une UI d'attente aux Traqueurs, les divise en deux
#           moitiés activables séparément par trigger, et peut les
#           éliminer tous via un troisième trigger.
#  Dépend de : team_manager_device  (via @editable TeamManager)
##############################################################################

using { /Fortnite.com/Devices }
using { /Fortnite.com/Characters }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Fortnite.com/UI }
using { /Verse.org/Colors }
using { /Verse.org/Colors/NamedColors }

traqueur_device := class(creative_device):

    # ── Références éditeur ───────────────────────────────────────────────────
    @editable
    TriggerDeactivatePremiereMoitie : trigger_device = trigger_device{}
    # Trigger A → désactive l'UI d'attente de la PREMIÈRE moitié

    @editable
    TriggerDeactivateDeuxiemeMoitie : trigger_device = trigger_device{}
    # Trigger B → désactive l'UI d'attente de la DEUXIÈME moitié

    @editable
    TriggerKillTraqueurs : trigger_device = trigger_device{}
    # Trigger C → élimine TOUS les Traqueurs encore actifs

    @editable
    EquipeTraqueurs : team_collection_device = team_collection_device{}

    @editable
    TeamManager : team_manager_device = team_manager_device{}

    # ── État interne ─────────────────────────────────────────────────────────
    var Traqueurs : []player = array{}
    # Joueurs enregistrés dans l'ordre d'arrivée

    # ── Lifecycle ────────────────────────────────────────────────────────────
    OnBegin<override>()<suspends> : void =
        spawn { EcouterTriggerPremiere() }
        spawn { EcouterTriggerDeuxieme() }
        spawn { EcouterTriggerKill() }

    # ── Listeners triggers ───────────────────────────────────────────────────
    EcouterTriggerPremiere()<suspends> : void =
        loop:
            TriggerDeactivatePremiereMoitie.TriggeredEvent.Await()
            DesactiverUIMoitie(true)

    EcouterTriggerDeuxieme()<suspends> : void =
        loop:
            TriggerDeactivateDeuxiemeMoitie.TriggeredEvent.Await()
            DesactiverUIMoitie(false)

    EcouterTriggerKill()<suspends> : void =
        loop:
            TriggerKillTraqueurs.TriggeredEvent.Await()
            EliminerTousLesTraqueurs()

    # ── Logique de groupe ────────────────────────────────────────────────────

    # IsPremiereMoitie : true  → retire l'UI des joueurs d'index [0..N/2[
    #                   false → retire l'UI des joueurs d'index [N/2..N[
    DesactiverUIMoitie(IsPremiereMoitie : logic) : void =
        Total := Traqueurs.Length
        Milieu := Total / 2
        var Index : int = 0
        for (Player : Traqueurs):
            EstDansPremiere := Index < Milieu
            if (IsPremiereMoitie = EstDansPremiere):
                if (PlayerUI := GetPlayerUI[Player]):
                    PlayerUI.RemoveAllWidgets()
            set Index = Index + 1

    EliminerTousLesTraqueurs() : void =
        for (Player : Traqueurs):
            if (FortChar := Player.GetFortCharacter[]):
                FortChar.Damage(99999.0)   # Dégâts fatals pour éliminer

    # ── API publique ─────────────────────────────────────────────────────────

    # Appelé par digicode_device quand le code Traqueur est validé.
    # Enregistre le joueur, lui assigne son équipe et affiche l'UI d'attente.
    AfficherUIAttentePourJoueur<public>(Player : player)<suspends> : void =
        # Nettoyer UI précédente (menu + digicode)
        if (PlayerUI := GetPlayerUI[Player]):
            PlayerUI.RemoveAllWidgets()

        # Assigner l'équipe
        TeamManager.AssignerTraqueur(Player)

        # Enregistrer le traqueur
        set Traqueurs = Traqueurs + array{Player}

        # Afficher l'UI d'attente (reste jusqu'à ce qu'un trigger la supprime)
        UIAttente := CreerUIAttente()
        if (PlayerUI := GetPlayerUI[Player]):
            PlayerUI.AddWidget(UIAttente, player_ui_slot{ZOrder := 2})

    # ── Création de l'UI ─────────────────────────────────────────────────────
    CreerUIAttente() : canvas =
        # ── Texte ──────────────────────────────────────────────────────────
        TexteMessage := text_block:
            DefaultText := StringToMessage("Veuillez patienter que les joueurs commencent à jouer")
            DefaultTextColor := color{R := 1.0, G := 1.0, B := 1.0}

        # ── Fond sombre semi-transparent ───────────────────────────────────
        FondSombre := color_block:
            DefaultColor := color{R := 0.0, G := 0.0, B := 0.0}
            DefaultOpacity := 0.75

        # ── Empilement vertical centré ─────────────────────────────────────
        PileContenu := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                stack_box_slot:
                    Widget := TexteMessage
                    Padding := margin{Top := 25.0, Left := 30.0, Bottom := 25.0, Right := 30.0}
                    HorizontalAlignment := horizontal_alignment.Center
                    VerticalAlignment := vertical_alignment.Center

        # ── Overlay fond + contenu ─────────────────────────────────────────
        PanneauOverlay := overlay:
            Slots := array:
                overlay_slot:
                    Widget := FondSombre
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                overlay_slot:
                    Widget := PileContenu
                    HorizontalAlignment := horizontal_alignment.Center
                    VerticalAlignment := vertical_alignment.Center

        # ── Canvas centré à l'écran ────────────────────────────────────────
        return canvas:
            Slots := array:
                canvas_slot:
                    Widget := PanneauOverlay
                    Anchors := anchors:
                        Minimum := vector2{X := 0.5, Y := 0.5}
                        Maximum := vector2{X := 0.5, Y := 0.5}
                    Offsets := margin{Top := 0.0, Left := 0.0, Right := 560.0, Bottom := 110.0}
                    Alignment := vector2{X := 0.5, Y := 0.5}
                    SizeToContent := false

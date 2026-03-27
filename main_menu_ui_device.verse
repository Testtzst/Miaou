##############################################################################
#  MODULE : main_menu_ui_device
#  Rôle   : Affiche le menu principal "Terminal Fortnite" à tous les joueurs
#           dès le début de la partie.  Quand un bouton de rôle est pressé,
#           ouvre le digicode en overlay (les deux UI restent visibles).
#
#  Visuel :
#   ┌────────────────────────────────────────┐
#   │        TERMINAL FORTNITE               │  ← titre jaune bold
#   │                                        │
#   │   ╔══════════════════════════════╗     │
#   │   ║         JOUEUR               ║     │  ← bouton jaune
#   │   ╠══════════════════════════════╣     │
#   │   ║   CONTROLLEUR DE JEUX        ║     │  ← bouton jaune
#   │   ╠══════════════════════════════╣     │
#   │   ║         TRAQUEUR             ║     │  ← bouton jaune
#   │   ╠══════════════════════════════╣     │
#   │   ║     INVITÉ MYSTÈRE ??        ║     │  ← bouton jaune
#   │   ╚══════════════════════════════╝     │
#   └────────────────────────────────────────┘
#
#  Dépend de : digicode_device  (via @editable DigiCode)
##############################################################################

using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Fortnite.com/UI }
using { /Verse.org/Colors }
using { /Verse.org/Colors/NamedColors }

main_menu_ui_device := class(creative_device):

    # ── Codes PIN configurables depuis l'éditeur ──────────────────────────────
    @editable
    CodeJoueur : int = 0
    # Code PIN pour le rôle JOUEUR

    @editable
    CodeControlleur : int = 0
    # Code PIN pour le rôle CONTROLLEUR DE JEUX

    @editable
    CodeTraqueur : int = 0
    # Code PIN pour le rôle TRAQUEUR

    @editable
    CodeInviteMystere : int = 0
    # Code PIN pour le rôle INVITÉ MYSTÈRE

    # ── Device digicode ────────────────────────────────────────────────────────
    @editable
    DigiCode : digicode_device = digicode_device{}
    # Connecter au device digicode_device placé dans le niveau

    # ── Lifecycle ────────────────────────────────────────────────────────────
    OnBegin<override>()<suspends> : void =
        # Afficher le menu pour chaque joueur déjà connecté
        for (Player : GetPlayspace().GetPlayers()):
            spawn { GererMenuJoueur(Player) }

        # Écouter les nouveaux joueurs qui rejoignent en cours de partie
        spawn { EcouterNouveauxJoueurs() }

    EcouterNouveauxJoueurs()<suspends> : void =
        loop:
            NouveauJoueur := GetPlayspace().PlayerAddedEvent().Await()
            if (Player := player[NouveauJoueur]):
                spawn { GererMenuJoueur(Player) }

    # ── Gestion menu par joueur ───────────────────────────────────────────────
    GererMenuJoueur(Player : player)<suspends> : void =
        # Construire et afficher le menu d'accueil
        UIResultat := CreerUIMenu()
        UICanvas := UIResultat.MonCanvas

        if (PlayerUI := GetPlayerUI[Player]):
            PlayerUI.AddWidget(UICanvas, player_ui_slot{ZOrder := 1})

        # Attendre le clic sur un des 4 boutons de rôle
        var RoleChoisi : string = ""
        var CodeChoisi : int = 0

        race:
            block:
                UIResultat.BtnJoueur.OnClick().Await()
                set RoleChoisi = "JOUEUR"
                set CodeChoisi = CodeJoueur
            block:
                UIResultat.BtnControlleur.OnClick().Await()
                set RoleChoisi = "CONTROLLEUR"
                set CodeChoisi = CodeControlleur
            block:
                UIResultat.BtnTraqueur.OnClick().Await()
                set RoleChoisi = "TRAQUEUR"
                set CodeChoisi = CodeTraqueur
            block:
                UIResultat.BtnInviteMystere.OnClick().Await()
                set RoleChoisi = "INVITE_MYSTERE"
                set CodeChoisi = CodeInviteMystere

        # Le menu d'accueil RESTE affiché (overlay avec le digicode)
        # Ouvrir le digicode par-dessus
        DigiCode.OuvrirDigicode(Player, CodeChoisi, RoleChoisi, UICanvas)

    # ── Construction de l'UI menu ─────────────────────────────────────────────
    ui_menu_result := class:
        MonCanvas       : canvas       = canvas{}
        BtnJoueur       : button_loud  = button_loud{}
        BtnControlleur  : button_loud  = button_loud{}
        BtnTraqueur     : button_loud  = button_loud{}
        BtnInviteMystere: button_loud  = button_loud{}

    CreerUIMenu() : ui_menu_result =
        # ── Couleurs ───────────────────────────────────────────────────────
        CouleurJaune := color{R := 1.0, G := 1.0, B := 0.0}
        CouleurNoir  := color{R := 0.0, G := 0.0, B := 0.0}
        CouleurBlanc := color{R := 1.0, G := 1.0, B := 1.0}
        CouleurFond  := color{R := 0.04, G := 0.04, B := 0.04}

        # ── Titre ─────────────────────────────────────────────────────────
        Titre := text_block:
            DefaultText := StringToMessage("TERMINAL FORTNITE")
            DefaultTextColor := CouleurJaune

        # ── 4 boutons de rôle (style button_loud = bold/prominent) ────────
        BtnJoueur := button_loud:
            DefaultText := StringToMessage("JOUEUR")

        BtnControlleur := button_loud:
            DefaultText := StringToMessage("CONTROLLEUR DE JEUX")

        BtnTraqueur := button_loud:
            DefaultText := StringToMessage("TRAQUEUR")

        BtnInviteMystere := button_loud:
            DefaultText := StringToMessage("INVITÉ MYSTÈRE ??")

        # ── Pile verticale des boutons ─────────────────────────────────────
        MakeBtnSlot(Btn : button_loud) : stack_box_slot =
            stack_box_slot:
                Widget := Btn
                Padding := margin{Top := 8.0, Left := 16.0, Bottom := 8.0, Right := 16.0}
                HorizontalAlignment := horizontal_alignment.Fill

        PileBoutons := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                MakeBtnSlot(BtnJoueur)
                MakeBtnSlot(BtnControlleur)
                MakeBtnSlot(BtnTraqueur)
                MakeBtnSlot(BtnInviteMystere)

        # ── Panneau complet (titre + boutons) ──────────────────────────────
        PanneauVertical := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                stack_box_slot:
                    Widget := Titre
                    Padding := margin{Top := 20.0, Left := 16.0, Bottom := 16.0, Right := 16.0}
                    HorizontalAlignment := horizontal_alignment.Center
                stack_box_slot:
                    Widget := PileBoutons
                    Padding := margin{Top := 0.0, Left := 0.0, Bottom := 16.0, Right := 0.0}
                    HorizontalAlignment := horizontal_alignment.Fill

        # ── Fond noir du panneau ────────────────────────────────────────────
        Fond := color_block:
            DefaultColor := CouleurFond
            DefaultOpacity := 0.95

        PanneauOverlay := overlay:
            Slots := array:
                overlay_slot:
                    Widget := Fond
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                overlay_slot:
                    Widget := PanneauVertical
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill

        # ── Canvas centré – légèrement en haut de l'écran ──────────────────
        MonCanvas := canvas:
            Slots := array:
                canvas_slot:
                    Widget := PanneauOverlay
                    Anchors := anchors:
                        Minimum := vector2{X := 0.5, Y := 0.45}
                        Maximum := vector2{X := 0.5, Y := 0.45}
                    Offsets := margin{Top := 0.0, Left := 0.0, Right := 380.0, Bottom := 360.0}
                    Alignment := vector2{X := 0.5, Y := 0.5}
                    SizeToContent := false

        return ui_menu_result:
            MonCanvas := MonCanvas
            BtnJoueur := BtnJoueur
            BtnControlleur := BtnControlleur
            BtnTraqueur := BtnTraqueur
            BtnInviteMystere := BtnInviteMystere

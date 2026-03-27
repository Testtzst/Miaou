##############################################################################
#  MODULE : digicode_device
#  Rôle   : Affiche un PIN pad (touches 0–9, DEL, ENTER, CANCEL) en overlay
#           par-dessus l'UI d'accueil.  Valide le code saisi et route vers
#           le bon module selon le rôle sélectionné.
#
#  Dépend de :
#    – joueur_group_device  (via @editable GroupeDevice)
#    – traqueur_device      (via @editable TraqueurDevice)
#    – invite_mystere_device(via @editable InviteDevice)
#    – team_manager_device  (via @editable TeamManager)
##############################################################################

using { /Fortnite.com/Devices }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/UI }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /Fortnite.com/UI }
using { /Verse.org/Colors }
using { /Verse.org/Colors/NamedColors }

# ── Constantes de rôle ────────────────────────────────────────────────────────
RoleJoueur         : string = "JOUEUR"
RoleControlleur    : string = "CONTROLLEUR"
RoleTraqueur       : string = "TRAQUEUR"
RoleInviteMystere  : string = "INVITE_MYSTERE"

digicode_device := class(creative_device):

    # ── Références éditeur ───────────────────────────────────────────────────
    @editable
    GroupeDevice : joueur_group_device = joueur_group_device{}

    @editable
    TraqueurDevice : traqueur_device = traqueur_device{}

    @editable
    InviteDevice : invite_mystere_device = invite_mystere_device{}

    @editable
    TeamManager : team_manager_device = team_manager_device{}

    # ── Lifecycle ────────────────────────────────────────────────────────────
    OnBegin<override>()<suspends> : void = return

    # ── API publique ─────────────────────────────────────────────────────────

    # Affiche le digicode pour Player avec CodeAttendu et Role.
    # Le canvas du menu principal (UIMenuCanvas) est gardé pour être retiré si succès.
    OuvrirDigicode<public>(Player : player, CodeAttendu : int, Role : string, UIMenuCanvas : canvas)<suspends> : void =
        spawn { SessionDigicode(Player, CodeAttendu, Role, UIMenuCanvas) }

    # ── Session digicode per-player ───────────────────────────────────────────
    SessionDigicode(Player : player, CodeAttendu : int, Role : string, UIMenuCanvas : canvas)<suspends> : void =
        var SaisieEnCours : string = ""
        var UICanvas : canvas = canvas{}
        var BtnOK : logic = false

        # Créer et afficher le digicode
        UIResultat := CreerUIDigicode(SaisieEnCours, "")
        set UICanvas = UIResultat.MonCanvas

        if (PlayerUI := GetPlayerUI[Player]):
            PlayerUI.AddWidget(UICanvas, player_ui_slot{ZOrder := 5})

        # Boucle de saisie
        loop:
            if (BtnOK):
                break

            # Rafraîchir l'UI avec la saisie actuelle
            if (PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(UICanvas)

            UINouveau := CreerUIDigicode(SaisieEnCours, "")
            set UICanvas = UINouveau.MonCanvas

            if (PlayerUI := GetPlayerUI[Player]):
                PlayerUI.AddWidget(UICanvas, player_ui_slot{ZOrder := 5})

            # Attendre une action : chiffre / DEL / ENTER / CANCEL
            race:
                # Chiffres 0–9
                block:
                    UINouveau.Btn0.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "0"
                block:
                    UINouveau.Btn1.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "1"
                block:
                    UINouveau.Btn2.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "2"
                block:
                    UINouveau.Btn3.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "3"
                block:
                    UINouveau.Btn4.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "4"
                block:
                    UINouveau.Btn5.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "5"
                block:
                    UINouveau.Btn6.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "6"
                block:
                    UINouveau.Btn7.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "7"
                block:
                    UINouveau.Btn8.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "8"
                block:
                    UINouveau.Btn9.OnClick().Await()
                    set SaisieEnCours = SaisieEnCours + "9"
                # DEL
                block:
                    UINouveau.BtnDel.OnClick().Await()
                    if (SaisieEnCours.Length > 0):
                        set SaisieEnCours = SaisieEnCours.Slice[0, SaisieEnCours.Length - 1]
                # ENTER → valider
                block:
                    UINouveau.BtnEnter.OnClick().Await()
                    SaisieInt := ParseInt(SaisieEnCours)
                    if (SaisieInt = CodeAttendu):
                        # Code correct
                        if (PlayerUI := GetPlayerUI[Player]):
                            PlayerUI.RemoveWidget(UICanvas)
                        RouterVersRole(Player, Role, UIMenuCanvas)
                        set BtnOK = true
                    else:
                        # Code incorrect → afficher erreur, vider la saisie
                        if (PlayerUI := GetPlayerUI[Player]):
                            PlayerUI.RemoveWidget(UICanvas)
                        UIErreur := CreerUIDigicode("", "CODE INCORRECT")
                        set UICanvas = UIErreur.MonCanvas
                        if (PlayerUI := GetPlayerUI[Player]):
                            PlayerUI.AddWidget(UICanvas, player_ui_slot{ZOrder := 5})
                        set SaisieEnCours = ""
                        # Petite pause pour laisser le joueur lire l'erreur
                        Sleep(1.5)
                # CANCEL → fermer le digicode uniquement
                block:
                    UINouveau.BtnCancel.OnClick().Await()
                    if (PlayerUI := GetPlayerUI[Player]):
                        PlayerUI.RemoveWidget(UICanvas)
                    set BtnOK = true  # Sortir de la boucle sans faire d'action

    # ── Routage après validation ──────────────────────────────────────────────
    RouterVersRole(Player : player, Role : string, UIMenuCanvas : canvas)<suspends> : void =
        if (Role = RoleJoueur):
            # Fermer le menu principal, garder le digicode déjà retiré
            if (PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(UIMenuCanvas)
            # Ouvrir le système de groupe
            GroupeDevice.AjouterJoueur(Player)

        else if (Role = RoleControlleur):
            # Fermer menu + digicode
            if (PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(UIMenuCanvas)
            TeamManager.AssignerControlleur(Player)

        else if (Role = RoleTraqueur):
            # Fermer menu
            if (PlayerUI := GetPlayerUI[Player]):
                PlayerUI.RemoveWidget(UIMenuCanvas)
            TraqueurDevice.AfficherUIAttentePourJoueur(Player)

        else if (Role = RoleInviteMystere):
            InviteDevice.ActiverPourJoueur(Player)

    # ── Helpers ───────────────────────────────────────────────────────────────

    # Convertit une chaîne de chiffres en entier (retourne -1 si invalide)
    ParseInt(S : string) : int =
        if (S.Length = 0):
            return -1
        var Resultat : int = 0
        for (C : S):
            Chiffre := CharToDigit(C)
            if (Chiffre >= 0):
                set Resultat = Resultat * 10 + Chiffre
            else:
                return -1
        return Resultat

    CharToDigit(C : char) : int =
        if (C = '0'):   return 0
        else if (C = '1'): return 1
        else if (C = '2'): return 2
        else if (C = '3'): return 3
        else if (C = '4'): return 4
        else if (C = '5'): return 5
        else if (C = '6'): return 6
        else if (C = '7'): return 7
        else if (C = '8'): return 8
        else if (C = '9'): return 9
        return -1

    # Affiche N étoiles pour masquer la saisie
    MasquerSaisie(S : string) : string =
        var Masque : string = ""
        for (_ : S):
            set Masque = Masque + "*"
        return Masque

    # ── Structure retour UI ────────────────────────────────────────────────────
    ui_digicode_result := class:
        MonCanvas : canvas = canvas{}
        Btn0 : button_quiet = button_quiet{}
        Btn1 : button_quiet = button_quiet{}
        Btn2 : button_quiet = button_quiet{}
        Btn3 : button_quiet = button_quiet{}
        Btn4 : button_quiet = button_quiet{}
        Btn5 : button_quiet = button_quiet{}
        Btn6 : button_quiet = button_quiet{}
        Btn7 : button_quiet = button_quiet{}
        Btn8 : button_quiet = button_quiet{}
        Btn9 : button_quiet = button_quiet{}
        BtnDel   : button_quiet = button_quiet{}
        BtnEnter : button_loud  = button_loud{}
        BtnCancel: button_quiet = button_quiet{}

    # ── Construction de l'UI PIN pad ──────────────────────────────────────────
    #
    #   ┌────────────────────────────────┐
    #   │    *** (saisie masquée)        │   ← TexteDisplay
    #   │    MESSAGE ERREUR              │   ← TexteErreur (vide si pas d'erreur)
    #   │ ┌──────┐ ┌──────┐ ┌──────┐    │
    #   │ │  1   │ │  2   │ │  3   │    │
    #   │ ├──────┤ ├──────┤ ├──────┤    │
    #   │ │  4   │ │  5   │ │  6   │    │
    #   │ ├──────┤ ├──────┤ ├──────┤    │
    #   │ │  7   │ │  8   │ │  9   │    │
    #   │ ├──────┤ ├──────┤ ├──────┤    │
    #   │ │ DEL  │ │  0   │ │ENTER │    │
    #   │ └──────┘ └──────┘ └──────┘    │
    #   │         [ ANNULER ]            │
    #   └────────────────────────────────┘

    CreerUIDigicode(Saisie : string, MessageErreur : string) : ui_digicode_result =
        CouleurNoir  := color{R := 0.0, G := 0.0, B := 0.0}
        CouleurBlanc := color{R := 1.0, G := 1.0, B := 1.0}
        CouleurRouge := color{R := 1.0, G := 0.15, B := 0.15}
        CouleurGrisFond := color{R := 0.12, G := 0.12, B := 0.12}

        # ── Affichage de la saisie (masquée) ──────────────────────────────
        AfficheSaisie := if (Saisie.Length > 0) then MasquerSaisie(Saisie) else "_ _ _ _"
        TexteDisplay := text_block:
            DefaultText := StringToMessage(AfficheSaisie)
            DefaultTextColor := CouleurBlanc

        TexteErreur := text_block:
            DefaultText := StringToMessage(MessageErreur)
            DefaultTextColor := CouleurRouge

        FondDisplay := color_block:
            DefaultColor := color{R := 0.18, G := 0.18, B := 0.18}

        DisplayOverlay := overlay:
            Slots := array:
                overlay_slot:
                    Widget := FondDisplay
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                overlay_slot:
                    Widget := TexteDisplay
                    HorizontalAlignment := horizontal_alignment.Center
                    VerticalAlignment := vertical_alignment.Center

        # ── Boutons chiffres ───────────────────────────────────────────────
        Btn1 := button_quiet{ DefaultText := StringToMessage("1") }
        Btn2 := button_quiet{ DefaultText := StringToMessage("2") }
        Btn3 := button_quiet{ DefaultText := StringToMessage("3") }
        Btn4 := button_quiet{ DefaultText := StringToMessage("4") }
        Btn5 := button_quiet{ DefaultText := StringToMessage("5") }
        Btn6 := button_quiet{ DefaultText := StringToMessage("6") }
        Btn7 := button_quiet{ DefaultText := StringToMessage("7") }
        Btn8 := button_quiet{ DefaultText := StringToMessage("8") }
        Btn9 := button_quiet{ DefaultText := StringToMessage("9") }
        Btn0 := button_quiet{ DefaultText := StringToMessage("0") }

        BtnDel := button_quiet{ DefaultText := StringToMessage("DEL") }
        BtnEnter := button_loud{ DefaultText := StringToMessage("ENTER") }
        BtnCancel := button_quiet{ DefaultText := StringToMessage("ANNULER") }

        # ── Grille 4 lignes × 3 colonnes ──────────────────────────────────
        MakeRow(A : widget, B : widget, C : widget) : stack_box =
            stack_box:
                Orientation := orientation.Horizontal
                Slots := array:
                    stack_box_slot:
                        Widget := A
                        Padding := margin{Top := 3.0, Left := 3.0, Bottom := 3.0, Right := 3.0}
                        HorizontalAlignment := horizontal_alignment.Fill
                    stack_box_slot:
                        Widget := B
                        Padding := margin{Top := 3.0, Left := 3.0, Bottom := 3.0, Right := 3.0}
                        HorizontalAlignment := horizontal_alignment.Fill
                    stack_box_slot:
                        Widget := C
                        Padding := margin{Top := 3.0, Left := 3.0, Bottom := 3.0, Right := 3.0}
                        HorizontalAlignment := horizontal_alignment.Fill

        Ligne1 := MakeRow(Btn1, Btn2, Btn3)
        Ligne2 := MakeRow(Btn4, Btn5, Btn6)
        Ligne3 := MakeRow(Btn7, Btn8, Btn9)
        Ligne4 := MakeRow(BtnDel, Btn0, BtnEnter)

        GrilleChiffres := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                stack_box_slot:
                    Widget := Ligne1
                    Padding := margin{Top := 2.0, Left := 0.0, Bottom := 2.0, Right := 0.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                stack_box_slot:
                    Widget := Ligne2
                    Padding := margin{Top := 2.0, Left := 0.0, Bottom := 2.0, Right := 0.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                stack_box_slot:
                    Widget := Ligne3
                    Padding := margin{Top := 2.0, Left := 0.0, Bottom := 2.0, Right := 0.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                stack_box_slot:
                    Widget := Ligne4
                    Padding := margin{Top := 2.0, Left := 0.0, Bottom := 2.0, Right := 0.0}
                    HorizontalAlignment := horizontal_alignment.Fill

        # ── Panneau complet ────────────────────────────────────────────────
        PanneauVertical := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                stack_box_slot:
                    Widget := DisplayOverlay
                    Padding := margin{Top := 12.0, Left := 12.0, Bottom := 6.0, Right := 12.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                stack_box_slot:
                    Widget := TexteErreur
                    Padding := margin{Top := 4.0, Left := 12.0, Bottom := 4.0, Right := 12.0}
                    HorizontalAlignment := horizontal_alignment.Center
                stack_box_slot:
                    Widget := GrilleChiffres
                    Padding := margin{Top := 6.0, Left := 12.0, Bottom := 6.0, Right := 12.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                stack_box_slot:
                    Widget := BtnCancel
                    Padding := margin{Top := 4.0, Left := 12.0, Bottom := 12.0, Right := 12.0}
                    HorizontalAlignment := horizontal_alignment.Center

        Fond := color_block:
            DefaultColor := CouleurGrisFond
            DefaultOpacity := 0.92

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

        MonCanvas := canvas:
            Slots := array:
                canvas_slot:
                    Widget := PanneauOverlay
                    Anchors := anchors:
                        Minimum := vector2{X := 0.5, Y := 0.5}
                        Maximum := vector2{X := 0.5, Y := 0.5}
                    Offsets := margin{Top := 0.0, Left := 0.0, Right := 280.0, Bottom := 420.0}
                    Alignment := vector2{X := 0.5, Y := 0.5}
                    SizeToContent := false

        return ui_digicode_result:
            MonCanvas := MonCanvas
            Btn0 := Btn0
            Btn1 := Btn1
            Btn2 := Btn2
            Btn3 := Btn3
            Btn4 := Btn4
            Btn5 := Btn5
            Btn6 := Btn6
            Btn7 := Btn7
            Btn8 := Btn8
            Btn9 := Btn9
            BtnDel := BtnDel
            BtnEnter := BtnEnter
            BtnCancel := BtnCancel

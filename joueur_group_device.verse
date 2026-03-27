##############################################################################
#  MODULE : joueur_group_device
#  Rôle   : Système de groupe style Fortnite pour les Joueurs.
#           – Liste des joueurs invitables (côté gauche)
#           – Membres du groupe (côté droit, max 2)
#           – Notification d'invitation (bannière noire, nom en rouge)
#           – Bouton QUITTER LE GROUPE (jaune) + bouton FERMER
#           – Quand le groupe est complet (2/2) → appel TeamManager.AssignerGroupe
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

# ── Classe d'état pour un groupe de 2 joueurs ────────────────────────────────
groupe_joueurs := class:
    var Membres : []player = array{}    # Leader en [0], invité en [1]

joueur_group_device := class(creative_device):

    # ── Références éditeur ───────────────────────────────────────────────────
    @editable
    TriggerDesactiverUIGroupe : trigger_device = trigger_device{}
    # Quand activé → cache l'UI de groupe pour TOUS les Joueurs

    @editable
    EquipeJoueurs : team_collection_device = team_collection_device{}

    @editable
    TeamManager : team_manager_device = team_manager_device{}

    # ── État interne ─────────────────────────────────────────────────────────
    var ListeJoueurs : []player = array{}
    # Tous les joueurs ayant choisi le rôle Joueur

    var Groupes : []groupe_joueurs = array{}
    # Groupes actifs

    var GroupeParJoueur : [player]int = map{}
    # Index du groupe pour chaque joueur

    # ── Lifecycle ────────────────────────────────────────────────────────────
    OnBegin<override>()<suspends> : void =
        spawn { EcouterTriggerDesactiver() }

    EcouterTriggerDesactiver()<suspends> : void =
        loop:
            TriggerDesactiverUIGroupe.TriggeredEvent.Await()
            for (Player : ListeJoueurs):
                if (PlayerUI := GetPlayerUI[Player]):
                    PlayerUI.RemoveAllWidgets()

    # ── Helpers ──────────────────────────────────────────────────────────────
    TrouverGroupeDuJoueur(Player : player) : ?groupe_joueurs =
        if (GIdx := GroupeParJoueur[Player]):
            if (G := Groupes[GIdx]):
                return option{G}
        return false

    TrouverIndexGroupe(Player : player) : ?int =
        if (GIdx := GroupeParJoueur[Player]):
            return option{GIdx}
        return false

    ObtenirNomJoueur(Player : player) : string =
        # Récupère le nom d'affichage du joueur
        if (FortChar := Player.GetFortCharacter[]):
            return FortChar.GetCreativeName()
        return "JOUEUR"

    # Crée un nouveau groupe dont Player est le leader
    CreerGroupe(Leader : player) : int =
        NouveauGroupe := groupe_joueurs{}
        set NouveauGroupe.Membres = array{Leader}
        set Groupes = Groupes + array{NouveauGroupe}
        NouvelIndex := Groupes.Length - 1
        set GroupeParJoueur[Leader] = NouvelIndex
        return NouvelIndex

    # Ajoute Player au groupe GIdx (slot invité)
    RejoindreGroupe(Player : player, GIdx : int) : void =
        if (G := Groupes[GIdx]):
            set G.Membres = G.Membres + array{Player}
            set GroupeParJoueur[Player] = GIdx

    # ── API publique ─────────────────────────────────────────────────────────

    # Appelé par digicode_device quand le code Joueur est validé.
    # Enregistre le joueur, lui assigne son équipe individuelle et affiche l'UI groupe.
    AjouterJoueur<public>(Player : player)<suspends> : void =
        # Nettoyer UI précédente (menu principal + digicode)
        if (PlayerUI := GetPlayerUI[Player]):
            PlayerUI.RemoveAllWidgets()

        # Équipe solo Joueur par défaut (sera changée en Groupe si groupe complet)
        TeamManager.AssignerJoueur(Player)

        # Enregistrer dans la liste globale
        set ListeJoueurs = ListeJoueurs + array{Player}

        # Créer un groupe solo pour ce joueur (en tant que leader)
        GIdx := CreerGroupe(Player)

        # Lancer la boucle UI interactive pour ce joueur
        spawn { BoucleUIGroupe(Player) }

    # ── Boucle principale UI d'un joueur ─────────────────────────────────────
    BoucleUIGroupe(Player : player)<suspends> : void =
        var ContinuerBoucle : logic = true
        loop:
            if (not ContinuerBoucle):
                break

            ResultatAction := AttendrActionMenu(Player)
            if (ResultatAction = "quitter"):
                QuitterGroupe(Player)
                set ContinuerBoucle = false
            else if (ResultatAction = "fermer"):
                # Fermer l'UI sans quitter le groupe
                if (PlayerUI := GetPlayerUI[Player]):
                    PlayerUI.RemoveAllWidgets()
                set ContinuerBoucle = false
            else:
                # L'action est une invitation envoyée → reboucler pour rafraîchir
                set ContinuerBoucle = true

    # Attend l'interaction du joueur sur le menu groupe et renvoie l'action.
    AttendrActionMenu(Player : player)<suspends> : string =
        # Construire la liste des joueurs invitables (hors groupe actuel du Player)
        JoueursInvitables := ObtenirJoueursInvitables(Player)
        NomLeader := ObtenirNomJoueur(Player)
        NomMembre2 := "VIDE"

        if (G := TrouverGroupeDuJoueur(Player)?):
            if (G.Membres.Length >= 2):
                if (Invite := G.Membres[1]):
                    set NomMembre2 = ObtenirNomJoueur(Invite)

        # Construire et afficher l'UI
        UIResultat := CreerUIGroupe(NomLeader, NomMembre2, JoueursInvitables)
        UICanvas := UIResultat.MonCanvas
        BtnsInviter := UIResultat.BoutonsInviter
        BtnQuitter := UIResultat.BoutonQuitter
        BtnFermer := UIResultat.BoutonFermer

        if (PlayerUI := GetPlayerUI[Player]):
            PlayerUI.AddWidget(UICanvas, player_ui_slot{ZOrder := 3})

        # Attendre la première interaction
        var Action : string = "fermer"
        race:
            block:
                BtnQuitter.OnClick().Await()
                set Action = "quitter"
            block:
                BtnFermer.OnClick().Await()
                set Action = "fermer"
            block:
                # Attendre clic sur un bouton d'invitation
                for (BtnInv : BtnsInviter):
                    race:
                        block:
                            BtnInv.Btn.OnClick().Await()
                            # Envoyer une invitation à ce joueur
                            spawn { EnvoyerInvitation(Player, BtnInv.Cible) }
                            set Action = "invite_envoyee"

        # Retirer l'UI courante avant de reboucler ou sortir
        if (PlayerUI := GetPlayerUI[Player]):
            PlayerUI.RemoveWidget(UICanvas)

        return Action

    # ── Logique d'invitation ──────────────────────────────────────────────────
    EnvoyerInvitation(Inviteur : player, Invite : player)<suspends> : void =
        # Vérifier que l'invité n'est pas déjà dans un groupe complet
        if (G := TrouverGroupeDuJoueur(Invite)?):
            if (G.Membres.Length >= 2):
                return

        NomInviteur := ObtenirNomJoueur(Inviteur)

        # Afficher la bannière d'invitation à l'invité
        UIInvitation := CreerUIInvitation(NomInviteur)
        UICanvas := UIInvitation.MonCanvas
        BtnAccepter := UIInvitation.BoutonAccepter
        BtnRefuser := UIInvitation.BoutonRefuser

        if (PlayerUI := GetPlayerUI[Invite]):
            PlayerUI.AddWidget(UICanvas, player_ui_slot{ZOrder := 10})

        # Attendre la réponse
        var Accepte : logic = false
        race:
            block:
                BtnAccepter.OnClick().Await()
                set Accepte = true
            block:
                BtnRefuser.OnClick().Await()
                set Accepte = false

        if (PlayerUI := GetPlayerUI[Invite]):
            PlayerUI.RemoveWidget(UICanvas)

        if (Accepte):
            # Récupérer le groupe de l'inviteur et y ajouter l'invité
            if (GIdx := TrouverIndexGroupe(Inviteur)?):
                if (G := Groupes[GIdx]):
                    if (G.Membres.Length < 2):
                        # Retirer l'invité de son propre groupe solo
                        if (OldGIdx := TrouverIndexGroupe(Invite)?):
                            if (OldG := Groupes[OldGIdx]):
                                set OldG.Membres = array{}

                        RejoindreGroupe(Invite, GIdx)

                        # Supprimer l'UI de groupe actuelle de l'invité (sera recréée)
                        if (PlayerUI := GetPlayerUI[Invite]):
                            PlayerUI.RemoveAllWidgets()
                        spawn { BoucleUIGroupe(Invite) }

                        # Groupe complet → changer les deux joueurs d'équipe
                        if (G.Membres.Length = 2):
                            TeamManager.AssignerGroupe(Inviteur)
                            TeamManager.AssignerGroupe(Invite)

    QuitterGroupe(Player : player) : void =
        if (GIdx := TrouverIndexGroupe(Player)?):
            if (G := Groupes[GIdx]):
                # Supprimer de la liste des membres
                var NouveauxMembres : []player = array{}
                for (M : G.Membres):
                    if (not (M = Player)):
                        set NouveauxMembres = NouveauxMembres + array{M}
                set G.Membres = NouveauxMembres

    # ── Helpers pour les joueurs invitables ───────────────────────────────────
    ObtenirJoueursInvitables(Player : player) : []player =
        var Invitables : []player = array{}
        if (G := TrouverGroupeDuJoueur(Player)?):
            if (G.Membres.Length >= 2):
                return Invitables   # Groupe déjà complet

        for (AutreJoueur : ListeJoueurs):
            if (not (AutreJoueur = Player)):
                # Vérifier que l'autre joueur n'est pas déjà dans un groupe complet
                if (AG := TrouverGroupeDuJoueur(AutreJoueur)?):
                    if (AG.Membres.Length < 2):
                        set Invitables = Invitables + array{AutreJoueur}
                else:
                    set Invitables = Invitables + array{AutreJoueur}
        return Invitables

    # ── Structures retour UI ──────────────────────────────────────────────────
    # (Verse ne supporte pas de vrais tuples multiretour, on utilise des classes)

    bouton_invite_data := class:
        Btn : button_quiet = button_quiet{}
        Cible : player = player{}

    ui_groupe_result := class:
        MonCanvas : canvas = canvas{}
        BoutonsInviter : []bouton_invite_data = array{}
        BoutonQuitter : button_loud = button_loud{}
        BoutonFermer : button_quiet = button_quiet{}

    ui_invitation_result := class:
        MonCanvas : canvas = canvas{}
        BoutonAccepter : button_quiet = button_quiet{}
        BoutonRefuser : button_quiet = button_quiet{}

    # ── Construction de l'UI groupe ───────────────────────────────────────────
    #
    #   ┌──────────────────────────────────────────────────────────┐
    #   │  INVITER UNE PERSONNE        │      VOTRE GROUPE         │
    #   │  ┌──────────────────────┐    │  ┌──────────────────────┐ │
    #   │  │ NOM_JOUEUR_1         │    │  │ NOM_LEADER           │ │
    #   │  ├──────────────────────┤    │  ├──────────────────────┤ │
    #   │  │ NOM_JOUEUR_2         │    │  │ VIDE                 │ │
    #   │  └──────────────────────┘    │  └──────────────────────┘ │
    #   │                              │  [QUITTER LE GROUPE]       │
    #   │         [FERMER]             │                            │
    #   └──────────────────────────────────────────────────────────┘

    CreerUIGroupe(NomLeader : string, NomMembre2 : string, JoueursInvitables : []player) : ui_groupe_result =
        # ── Couleurs ───────────────────────────────────────────────────────
        CouleurJaune := color{R := 1.0, G := 1.0, B := 0.0}
        CouleurNoir  := color{R := 0.0, G := 0.0, B := 0.0}
        CouleurBlanc := color{R := 1.0, G := 1.0, B := 1.0}
        CouleurGris  := color{R := 0.55, G := 0.55, B := 0.55}

        # ── Panneau gauche : liste des joueurs invitables ──────────────────
        TitreGauche := text_block:
            DefaultText := StringToMessage("INVITER UNE PERSONNE")
            DefaultTextColor := CouleurBlanc

        var BoutonsInvitation : []bouton_invite_data = array{}
        var SlotsListeGauche : []stack_box_slot = array{}

        # Slot titre
        set SlotsListeGauche = SlotsListeGauche + array:
            stack_box_slot:
                Widget := TitreGauche
                Padding := margin{Top := 8.0, Left := 10.0, Bottom := 8.0, Right := 10.0}
                HorizontalAlignment := horizontal_alignment.Center

        for (JoueurInvitable : JoueursInvitables):
            NomInvitable := ObtenirNomJoueur(JoueurInvitable)
            BtnInviter := button_quiet:
                DefaultText := StringToMessage(NomInvitable)

            BtnData := bouton_invite_data:
                Btn := BtnInviter
                Cible := JoueurInvitable

            set BoutonsInvitation = BoutonsInvitation + array{BtnData}
            set SlotsListeGauche = SlotsListeGauche + array:
                stack_box_slot:
                    Widget := BtnInviter
                    Padding := margin{Top := 4.0, Left := 6.0, Bottom := 4.0, Right := 6.0}
                    HorizontalAlignment := horizontal_alignment.Fill

        ListeGauche := stack_box:
            Orientation := orientation.Vertical
            Slots := SlotsListeGauche

        # ── Panneau droit : membres du groupe ─────────────────────────────
        TitreDroit := text_block:
            DefaultText := StringToMessage("VOTRE GROUPE")
            DefaultTextColor := CouleurBlanc

        SlotLeader := text_block:
            DefaultText := StringToMessage(NomLeader)
            DefaultTextColor := CouleurNoir

        SlotLeaderBg := color_block:
            DefaultColor := CouleurGris

        SlotLeaderOverlay := overlay:
            Slots := array:
                overlay_slot:
                    Widget := SlotLeaderBg
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                overlay_slot:
                    Widget := SlotLeader
                    HorizontalAlignment := horizontal_alignment.Center
                    VerticalAlignment := vertical_alignment.Center

        SlotMembre2 := text_block:
            DefaultText := StringToMessage(NomMembre2)
            DefaultTextColor := CouleurNoir

        SlotMembre2Bg := color_block:
            DefaultColor := CouleurGris

        SlotMembre2Overlay := overlay:
            Slots := array:
                overlay_slot:
                    Widget := SlotMembre2Bg
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                overlay_slot:
                    Widget := SlotMembre2
                    HorizontalAlignment := horizontal_alignment.Center
                    VerticalAlignment := vertical_alignment.Center

        BtnQuitter := button_loud:
            DefaultText := StringToMessage("QUITTER LE GROUPE")

        ListeDroite := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                stack_box_slot:
                    Widget := TitreDroit
                    Padding := margin{Top := 8.0, Left := 10.0, Bottom := 8.0, Right := 10.0}
                    HorizontalAlignment := horizontal_alignment.Center
                stack_box_slot:
                    Widget := SlotLeaderOverlay
                    Padding := margin{Top := 4.0, Left := 6.0, Bottom := 4.0, Right := 6.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                stack_box_slot:
                    Widget := SlotMembre2Overlay
                    Padding := margin{Top := 4.0, Left := 6.0, Bottom := 4.0, Right := 6.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                stack_box_slot:
                    Widget := BtnQuitter
                    Padding := margin{Top := 12.0, Left := 6.0, Bottom := 4.0, Right := 6.0}
                    HorizontalAlignment := horizontal_alignment.Center

        # ── Bouton FERMER ──────────────────────────────────────────────────
        BtnFermer := button_quiet:
            DefaultText := StringToMessage("FERMER")

        # ── Corps principal (deux colonnes) ───────────────────────────────
        Corps := stack_box:
            Orientation := orientation.Horizontal
            Slots := array:
                stack_box_slot:
                    Widget := ListeGauche
                    Padding := margin{Top := 0.0, Left := 0.0, Bottom := 0.0, Right := 10.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                stack_box_slot:
                    Widget := ListeDroite
                    Padding := margin{Top := 0.0, Left := 10.0, Bottom := 0.0, Right := 0.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill

        # ── Panneau complet vertical ───────────────────────────────────────
        PanneauVertical := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                stack_box_slot:
                    Widget := Corps
                    Padding := margin{Top := 10.0, Left := 10.0, Bottom := 10.0, Right := 10.0}
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                stack_box_slot:
                    Widget := BtnFermer
                    Padding := margin{Top := 6.0, Left := 10.0, Bottom := 10.0, Right := 10.0}
                    HorizontalAlignment := horizontal_alignment.Center

        # ── Fond sombre ────────────────────────────────────────────────────
        Fond := color_block:
            DefaultColor := CouleurNoir
            DefaultOpacity := 0.88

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

        # ── Canvas global centré ──────────────────────────────────────────
        MonCanvas := canvas:
            Slots := array:
                canvas_slot:
                    Widget := PanneauOverlay
                    Anchors := anchors:
                        Minimum := vector2{X := 0.5, Y := 0.5}
                        Maximum := vector2{X := 0.5, Y := 0.5}
                    Offsets := margin{Top := 0.0, Left := 0.0, Right := 780.0, Bottom := 480.0}
                    Alignment := vector2{X := 0.5, Y := 0.5}
                    SizeToContent := false

        return ui_groupe_result:
            MonCanvas := MonCanvas
            BoutonsInviter := BoutonsInvitation
            BoutonQuitter := BtnQuitter
            BoutonFermer := BtnFermer

    # ── Construction de l'UI d'invitation ────────────────────────────────────
    #
    #   ┌────────────────────────────────────────────────────────────────┐
    #   │    [NOM_EN_ROUGE] AIMERAIT T'INVITER DANS SON GROUPE           │
    #   │            [REFUSER]          [ACCEPTER]                       │
    #   └────────────────────────────────────────────────────────────────┘

    CreerUIInvitation(NomInviteur : string) : ui_invitation_result =
        CouleurRouge  := color{R := 1.0, G := 0.0, B := 0.0}
        CouleurBlanc  := color{R := 1.0, G := 1.0, B := 1.0}
        CouleurNoir   := color{R := 0.0, G := 0.0, B := 0.0}

        # Nom de l'inviteur en rouge
        TexteNom := text_block:
            DefaultText := StringToMessage(NomInviteur)
            DefaultTextColor := CouleurRouge

        # Suite du message en blanc
        TexteSuite := text_block:
            DefaultText := StringToMessage(" AIMERAIT T'INVITER DANS SON GROUPE")
            DefaultTextColor := CouleurBlanc

        # Ligne de texte (nom rouge + suite blanche)
        LigneMessage := stack_box:
            Orientation := orientation.Horizontal
            Slots := array:
                stack_box_slot:
                    Widget := TexteNom
                    Padding := margin{Top := 0.0, Left := 0.0, Bottom := 0.0, Right := 4.0}
                    VerticalAlignment := vertical_alignment.Center
                stack_box_slot:
                    Widget := TexteSuite
                    Padding := margin{Top := 0.0, Left := 4.0, Bottom := 0.0, Right := 0.0}
                    VerticalAlignment := vertical_alignment.Center

        BtnRefuser := button_quiet:
            DefaultText := StringToMessage("REFUSER")

        BtnAccepter := button_quiet:
            DefaultText := StringToMessage("ACCEPTER")

        LigneBoutons := stack_box:
            Orientation := orientation.Horizontal
            Slots := array:
                stack_box_slot:
                    Widget := BtnRefuser
                    Padding := margin{Top := 0.0, Left := 0.0, Bottom := 0.0, Right := 20.0}
                stack_box_slot:
                    Widget := BtnAccepter
                    Padding := margin{Top := 0.0, Left := 20.0, Bottom := 0.0, Right := 0.0}

        ContenuVertical := stack_box:
            Orientation := orientation.Vertical
            Slots := array:
                stack_box_slot:
                    Widget := LigneMessage
                    Padding := margin{Top := 18.0, Left := 20.0, Bottom := 14.0, Right := 20.0}
                    HorizontalAlignment := horizontal_alignment.Center
                stack_box_slot:
                    Widget := LigneBoutons
                    Padding := margin{Top := 6.0, Left := 20.0, Bottom := 18.0, Right := 20.0}
                    HorizontalAlignment := horizontal_alignment.Center

        Fond := color_block:
            DefaultColor := CouleurNoir
            DefaultOpacity := 0.85

        PanneauOverlay := overlay:
            Slots := array:
                overlay_slot:
                    Widget := Fond
                    HorizontalAlignment := horizontal_alignment.Fill
                    VerticalAlignment := vertical_alignment.Fill
                overlay_slot:
                    Widget := ContenuVertical
                    HorizontalAlignment := horizontal_alignment.Center
                    VerticalAlignment := vertical_alignment.Center

        MonCanvas := canvas:
            Slots := array:
                canvas_slot:
                    Widget := PanneauOverlay
                    Anchors := anchors:
                        Minimum := vector2{X := 0.5, Y := 0.6}
                        Maximum := vector2{X := 0.5, Y := 0.6}
                    Offsets := margin{Top := 0.0, Left := 0.0, Right := 700.0, Bottom := 130.0}
                    Alignment := vector2{X := 0.5, Y := 0.5}
                    SizeToContent := false

        return ui_invitation_result:
            MonCanvas := MonCanvas
            BoutonAccepter := BtnAccepter
            BoutonRefuser := BtnRefuser

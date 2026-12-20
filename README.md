# 7CARDS en ligne (Supabase)

Contenu : `index.html` (le jeu), `supabase/schema.sql` + `supabase/migrations/` (base + matchmaking), `manifest.webmanifest` + `icons/` + `sw.js` (icône d'application / PWA), `.github/workflows/keep-supabase-awake.yml` (anti-pause).

**Comptes 100 % en ligne** : aucun compte stocké sur l'appareil. Connexion par email/mot de passe ou avec Google, via Supabase Auth ; le profil (pseudo, avatar, réglages, Elo, statistiques, historique) est hébergé dans la table `profiles` et se retrouve sur n'importe quel appareil après connexion. Le mode invité reste disponible pour jouer sans compte.

## 1. Supabase (gratuit)
1. Crée un projet sur supabase.com.
2. SQL Editor → colle `supabase/schema.sql` → Run.
3. Authentication : la configuration en ligne (URL du site, redirections autorisées, confirmation email désactivée) est dans `supabase/config.jsonc` ; applique-la avec `supabase config push`.
4. Connexion Google (optionnel) : crée un client OAuth « Application Web » dans Google Cloud Console, avec l'URI de redirection `https://TON-PROJET.supabase.co/auth/v1/callback`, puis colle le Client ID et le Client Secret dans Supabase → Authentication → Providers → Google et active le fournisseur.
5. Project Settings → API : copie l'URL et la clé anon / publishable.
6. Ouvre `index.html`, cherche `SB_URL` (tout en bas) et colle les deux valeurs. Cette clé est publique par conception ; la sécurité vient des règles RLS du SQL.

## 2. Héberger le site (gratuit)
Les pages statiques sont gratuites partout. Le plus simple : **GitHub Pages**, comme le dépôt sert déjà pour l'anti-pause.
1. Crée un dépôt public GitHub, envoie tout le contenu de ce dossier.
2. Settings → Pages → Deploy from a branch → `main` / root.
3. Domaine perso (7cards.com) : Settings → Pages → Custom domain, puis un enregistrement CNAME chez ton registrar.
Alternatives équivalentes : Cloudflare Pages, Netlify.

## 3. Garder Supabase toujours allumé
Un projet gratuit se met en pause après 7 jours sans activité. Trois filets de sécurité, à cumuler :
1. **GitHub Actions** (déjà dans le dépôt) : Settings → Secrets and variables → Actions → ajoute `SUPABASE_URL` et `SUPABASE_KEY`, puis Actions → « Keep Supabase awake » → Run workflow pour tester. Il tourne ensuite tous les 2 jours. Attention : GitHub peut désactiver les workflows planifiés d'un dépôt public sans activité pendant longtemps, d'où le filet 2.
2. **cron-job.org** (gratuit, indépendant de GitHub) : crée un job toutes les 12 h, méthode POST, URL `https://TON-PROJET.supabase.co/rest/v1/rpc/keepalive_ping`, en-têtes `apikey: TA_CLE` et `Content-Type: application/json`, corps `{}`.
3. Le jeu lui-même appelle `keepalive_ping` à chaque visite.
Aucune méthode n'est garantie par Supabase. Si le projet se met quand même en pause, tu peux le restaurer depuis le dashboard pendant 90 jours. Garde les pings légers (quelques-uns par jour).

## Limites à connaître
- Le matchmaking apparie les joueurs, puis la partie passe en connexion directe WebRTC (signalée via Supabase Realtime). L'hôte fait tourner la partie : ce n'est pas un serveur de jeu autoritaire, un hôte malhonnête pourrait tricher.
- L'Elo est mis à jour par le client : un joueur technique pourrait le modifier. Pour un classement fiable, il faudra une Edge Function qui valide les résultats.
- Le WebRTC peut échouer derrière certains réseaux stricts (4G, Wi-Fi d'entreprise) sans serveur TURN.
- Le jeu a 2 humains + 2 IA par match. Sans autre joueur en ligne après 25 s, il propose une partie classée contre des IA.

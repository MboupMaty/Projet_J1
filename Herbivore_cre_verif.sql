set schema 'Herbivorie';
-- Fonction de vérification de la compacité de la table Taux
-- La compacité signifie que les intervalles [tMin, tMax] doivent :
-- 1. Couvrir exactement [0..100]
-- 2. Ne pas se chevaucher
-- 3. Être contigus sans trous
--
-- Exemples valides (compacts) :
-- A : [0, 20],   B : [21, 50],   C : [51, 100]  --> Union = [0..100], pas de chevauchement, pas de trou
-- X : [0, 25],   Y : [26, 75],   Z : [76, 100]  --> Union = [0..100], pas de chevauchement, pas de trou

create or replace function Test_Taux_compacite(sMin Taux_val, sMax Taux_val)
returns boolean
language sql
immutable
as $$
  select
    case
      -- Condition 1 : La table ne doit pas être vide
      when (select count(*) from Taux) = 0 then false

      -- Condition 2 : min(tMin) doit être 0
      when (select min(tMin) from Taux) <> sMin then false

      -- Condition 3 max(tMax) doit être 100
      when (select max(tMax) from Taux) <> sMax then false

      -- Condition 4 : Aucun chevauchement entre intervalles
      -- Deux intervalles [tMin1, tMax1] et [tMin2, tMax2] se chevauchent si :
      -- tMin1 <= tMax2 AND tMin2 <= tMax1
      -- Ex : [4, 16] et [10, 25] se chevauchent car 4 <= 25 et 10 <= 16
      -- Ex : [0, 20] et [21, 50] ne se chevauchent pas car 0 <= 50 mais 21 > 20
      when exists (
        select 1
        from Taux t1
        where exists (
          select 1
          from Taux t2
          where t1.tCat <> t2.tCat
            and t1.tMin <= t2.tMax
            and t2.tMin <= t1.tMax
        )
      ) then false

      -- Condition 5 : Aucun trou entre intervalles (contigüité)
      -- Si [tMin1, tMax1] et [tMin2, tMax2] sont contigus :
      -- tMax1 + 1 = tMin2 (ou vice-versa)
      -- Ex : [0, 20] et [21, 50] sont contigus car 20 + 1 = 21
      -- Ex : [0, 20] et [22, 100] ont un trou à 21
      when exists (
        select 1
        from Taux t1
        where exists (
          select 1
          from Taux t2
          where t1.tCat <> t2.tCat
            and t1.tMin > t2.tMax
            and t2.tMax + 1 < t1.tMin
        )
      ) then false

      else true
    end
$$;

-- Fonction pour vérifier que tMin <= tMax dans chaque enregistrement

-- Ex valide : A avec tMin=0, tMax=20
-- Ex invalide : A avec tMin=25, tMax=10

create or replace function Test_Taux_min_max()
returns boolean
language sql
immutable
as $$
  select count(*) = 0
  from Taux
  where tMin > tMax
$$;

-- Fonction trigger pour vérifier tMin <= tMax
-- Cette fonction lève une exception si tMin > tMax

create or replace function Taux_check_min_max()
returns trigger
language plpgsql
as $$
begin
  if new.tMin > new.tMax then
    raise exception 'Erreur : tMin > tMax. L''intervalle est inversé.';
  end if;
  return new;
end;
$$;


-- Fonction trigger pour vérifier la compacité
-- Cette fonction lève une exception si la compacité n'est pas respectée

create or replace function Taux_check_compacite()
returns trigger
language plpgsql
as $$
begin
  if not Test_Taux_compacite(0, 100) then
    raise exception 'Erreur : les intervalles ne couvrent pas [0..100], se chevauchent ou ont des trous.';
  end if;
  return null;
end;
$$;


-- Trigger BEFORE pour vérifier que tMin <= tMax
-- NOTE : Ce trigger vérifie AVANT chaque insertion ou modification
-- que tMin ne dépasse pas tMax. Si la condition est violée, l'opération
-- est rejetée et l'exception est levée.

create trigger Taux_verif_min_max
before insert or update on Taux
for each row
execute function Taux_check_min_max();

-- Trigger AFTER pour vérifier la compacité
-- NOTE : Ce trigger vérifie APRÈS chaque insertion, modification ou suppression
-- que la compacité de la table est respectée. Si la compacité n'est pas
-- respectée (intervalles se chevauchent, ont des trous, ou ne couvrent pas [0..100]),
-- l'opération est rejetée et l'exception est levée.

create trigger Taux_verif_compacite
after insert or update or delete on Taux
for each statement
execute function Taux_check_compacite();
-- NOTE : Comment vérifier que obs_T1.tMin >= obs_F1.tMin + obs_C1.tMin ?
-- RÉPONSE : On utilise un trigger BEFORE INSERT OR UPDATE qui compare les valeurs tMin
-- des intervalles stockés dans la table Taux. La vérification doit récupérer les tMin
-- de obs_F1, obs_C1 et obs_T1 depuis la table Taux et vérifier : Taux[obs_T1].tMin >= Taux[obs_F1].tMin + Taux[obs_C1].tMin

-- NOTE : Comment vérifier que obs_T2.tMin >= obs_F2.tMin + obs_C2.tMin ?
-- RÉPONSE : Même logique que obs_T1/obs_F1/obs_C1, mais pour les mesures à 2 mètres de hauteur.

-- NOTE : Que faudrait-il faire pour les tMax ?
-- RÉPONSE : La contrainte sur tMax est différente : obs_T1.tMax <= obs_F1.tMax + obs_C1.tMax
-- car l'obstruction totale ne peut pas dépasser la somme des obstructions feuillues et conifériennes.

-- NOTE : Que faudrait-il suggérer aux collègues écologistes ?
-- RÉPONSE : Leur expliquer que l'obstruction totale (T) doit être logiquement entre
-- la valeur maximale de F et C seuls, et au maximum la somme de F + C.
-- Les limites réalistes sont : max(F, C) <= T <= min(100, F + C)

-- NOTE : Quels outils pourrions-nous leur fournir ?
-- RÉPONSE : 1) Des triggers de validation pour s'assurer de la cohérence des données à l'insertion.
-- 2) Une vue qui affiche les obstructions avec leurs valeurs et un avertissement en cas d'incohérence.
-- 3) Une procédure de vérification qui audit l'historique des placettes et identifie les anomalies.
-- 4) Une documentation écologique expliquant les contraintes métier.
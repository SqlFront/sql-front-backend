--
-- PostgreSQL database dump
--

-- Dumped from database version 15.13
-- Dumped by pg_dump version 15.13

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: battle; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.battle (
    id bigint NOT NULL,
    battle_name character varying NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    location character varying NOT NULL,
    result character varying NOT NULL,
    importance_level character varying,
    CONSTRAINT battle_importance_level_check CHECK (((importance_level)::text = ANY (ARRAY[('стратегическая'::character varying)::text, ('фронтовая'::character varying)::text, ('тактическая'::character varying)::text])))
);


ALTER TABLE public.battle OWNER TO postgres;

--
-- Name: battle_enemy_unit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.battle_enemy_unit (
    battle_id bigint NOT NULL,
    enemy_unit_id bigint NOT NULL
);


ALTER TABLE public.battle_enemy_unit OWNER TO postgres;

--
-- Name: COLUMN battle_enemy_unit.battle_id; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.battle_enemy_unit.battle_id IS 'Связь между боями и участвовавшими немецкими частями';


--
-- Name: battle_military_unit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.battle_military_unit (
    battle_id bigint NOT NULL,
    unit_id bigint NOT NULL
);


ALTER TABLE public.battle_military_unit OWNER TO postgres;

--
-- Name: TABLE battle_military_unit; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.battle_military_unit IS 'Связь между сражениями и участвовавшими советскими частями';


--
-- Name: enemy_unit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.enemy_unit (
    id bigint NOT NULL,
    unit_name character varying NOT NULL,
    unit_type character varying,
    commander character varying,
    location character varying,
    formation_date date NOT NULL,
    destruction_date date,
    CONSTRAINT enemy_unit_unit_type_check CHECK (((unit_type)::text = ANY (ARRAY[('танковая'::character varying)::text, ('пехотная'::character varying)::text, ('авиационная'::character varying)::text, ('СС'::character varying)::text, ('артиллерийская'::character varying)::text, ('резервная'::character varying)::text])))
);


ALTER TABLE public.enemy_unit OWNER TO postgres;

--
-- Name: TABLE enemy_unit; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.enemy_unit IS 'Подразделения вермахта и СС с историческими данными';


--
-- Name: COLUMN enemy_unit.unit_type; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.enemy_unit.unit_type IS 'Тип подразделения: танковая, пехотная, авиационная, СС и др.';


--
-- Name: COLUMN enemy_unit.commander; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.enemy_unit.commander IS 'Командир части на момент наибольшей активности';


--
-- Name: equipment; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.equipment (
    id bigint NOT NULL,
    unit_id bigint,
    equipment_type character varying NOT NULL,
    item_name character varying NOT NULL,
    quantity integer NOT NULL,
    last_replenishment date NOT NULL
);


ALTER TABLE public.equipment OWNER TO postgres;

--
-- Name: equipment_assignment; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.equipment_assignment (
    id bigint NOT NULL,
    soldier_id bigint,
    equipment_id bigint,
    issue_date date NOT NULL,
    quantity integer NOT NULL
);


ALTER TABLE public.equipment_assignment OWNER TO postgres;

--
-- Name: equipment_audit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.equipment_audit (
    id integer NOT NULL,
    item_name character varying NOT NULL,
    added_at date DEFAULT CURRENT_DATE
);


ALTER TABLE public.equipment_audit OWNER TO postgres;

--
-- Name: equipment_audit_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.equipment_audit_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.equipment_audit_id_seq OWNER TO postgres;

--
-- Name: equipment_audit_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.equipment_audit_id_seq OWNED BY public.equipment_audit.id;


--
-- Name: medal; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.medal (
    id bigint NOT NULL,
    medal_name character varying NOT NULL,
    establishment_date date NOT NULL,
    award_criteria text
);


ALTER TABLE public.medal OWNER TO postgres;

--
-- Name: military_service; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.military_service (
    id bigint NOT NULL,
    soldier_id bigint,
    unit_id bigint,
    start_date date NOT NULL,
    end_date date
);


ALTER TABLE public.military_service OWNER TO postgres;

--
-- Name: military_service_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.military_service_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.military_service_id_seq OWNER TO postgres;

--
-- Name: military_service_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.military_service_id_seq OWNED BY public.military_service.id;

--
-- Name: military_unit; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.military_unit (
    id bigint NOT NULL,
    unit_name character varying NOT NULL,
    unit_type character varying NOT NULL,
    location character varying NOT NULL,
    formation_date date NOT NULL,
    combat_efficiency numeric
);


ALTER TABLE public.military_unit OWNER TO postgres;

--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.schema_migrations (
    id integer NOT NULL,
    version character varying(255) NOT NULL,
    applied_at timestamp with time zone DEFAULT now() NOT NULL
);


ALTER TABLE public.schema_migrations OWNER TO postgres;

--
-- Name: schema_migrations_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.schema_migrations_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER TABLE public.schema_migrations_id_seq OWNER TO postgres;

--
-- Name: schema_migrations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.schema_migrations_id_seq OWNED BY public.schema_migrations.id;


--
-- Name: soldier; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.soldier (
    id bigint NOT NULL,
    full_name character varying NOT NULL,
    birth_year integer NOT NULL,
    gender character varying,
    rank character varying NOT NULL,
    branch character varying NOT NULL,
    enlistment_city character varying NOT NULL,
    status character varying,
    enlistment_date date NOT NULL,
    CONSTRAINT soldier_gender_check CHECK (((gender)::text = ANY (ARRAY[('мужской'::character varying)::text, ('женский'::character varying)::text]))),
    CONSTRAINT soldier_status_check CHECK (((status)::text = ANY (ARRAY[('жив'::character varying)::text, ('убит'::character varying)::text, ('пропал без вести'::character varying)::text, ('ранен'::character varying)::text])))
);


ALTER TABLE public.soldier OWNER TO postgres;

--
-- Name: soldier_medal; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.soldier_medal (
    soldier_id bigint NOT NULL,
    medal_id bigint NOT NULL,
    award_date date NOT NULL
);


ALTER TABLE public.soldier_medal OWNER TO postgres;

--
-- Name: equipment_audit id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_audit ALTER COLUMN id SET DEFAULT nextval('public.equipment_audit_id_seq'::regclass);


--
-- Name: military_service id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_service ALTER COLUMN id SET DEFAULT nextval('public.military_service_id_seq'::regclass);


--
-- Name: schema_migrations id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.schema_migrations ALTER COLUMN id SET DEFAULT nextval('public.schema_migrations_id_seq'::regclass);


--
-- Data for Name: battle; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle VALUES (1, 'Оборона Брестской крепости', '1941-06-22', '1941-06-29', 'Брест', 'сдерживание противника', 'стратегическая');
INSERT INTO public.battle VALUES (2, 'Битва за Москву', '1941-09-30', '1942-04-20', 'Москва', 'победа СССР', 'стратегическая');
INSERT INTO public.battle VALUES (3, 'Сталинградская битва', '1942-07-17', '1943-02-02', 'Сталинград', 'окружение армии Паулюса', 'стратегическая');
INSERT INTO public.battle VALUES (4, 'Курская битва', '1943-07-05', '1943-08-23', 'Курск', 'разгром немецких танковых сил', 'стратегическая');
INSERT INTO public.battle VALUES (5, 'Операция "Багратион"', '1944-06-23', '1944-08-29', 'Белоруссия', 'освобождение Белоруссии', 'стратегическая');
INSERT INTO public.battle VALUES (7, 'Оборона Севастополя', '1941-10-30', '1942-07-04', 'Севастополь', 'временная потеря города', 'тактическая');
INSERT INTO public.battle VALUES (8, 'Битва за Берлин', '1945-04-16', '1945-05-08', 'Берлин', 'взятие столицы Рейха', 'стратегическая');
INSERT INTO public.battle VALUES (10, 'Будапештская операция', '1944-10-29', '1945-02-13', 'Венгрия', 'капитуляция гарнизона', 'тактическая');
INSERT INTO public.battle VALUES (13, 'Харьковская операция', '1942-05-12', '1942-05-28', 'Харьков', 'окружение советских войск', 'фронтовая');
INSERT INTO public.battle VALUES (14, 'Смоленское сражение', '1941-07-10', '1941-09-10', 'Смоленск', 'задержка наступления на Москву', 'стратегическая');
INSERT INTO public.battle VALUES (6, 'Блокада Ленинграда', '1941-09-08', '1944-01-27', 'Ленинград', 'полное снятие блокады', 'фронтовая');
INSERT INTO public.battle VALUES (9, 'Висло-Одерская операция', '1945-01-12', '1945-02-03', 'Польша', 'освобождение значительной части Польши', 'фронтовая');
INSERT INTO public.battle VALUES (11, 'Ржевская битва', '1942-01-08', '1943-03-31', 'Ржев', 'отступление немецких войск', 'фронтовая');
INSERT INTO public.battle VALUES (12, 'Оборона Заполярья', '1941-06-29', '1944-11-01', 'Мурманск', 'срыв плана "Серебряная лисица"', 'тактическая');
INSERT INTO public.battle VALUES (15, 'Битва за Днепр', '1943-08-24', '1943-12-23', 'Днепр', 'форсирование Днепра, создание плацдармов и освобождение Киева', 'стратегическая');
INSERT INTO public.battle VALUES (16, 'Таллинский переход', '1941-08-27', '1941-08-30', 'Балтийское море', 'эвакуация флота', 'тактическая');
INSERT INTO public.battle VALUES (17, 'Демянская операция', '1942-01-07', '1942-05-25', 'Новгородская обл.', 'окружение демянской группировки', 'фронтовая');
INSERT INTO public.battle VALUES (18, 'Прорыв блокады Ленинграда', '1943-01-12', '1943-01-30', 'Ленинград', 'операция "Искра"', 'стратегическая');
INSERT INTO public.battle VALUES (19, 'Корсунь-Шевченковская операция', '1944-01-24', '1944-02-17', 'Украина', 'разгром группировки вермахта', 'фронтовая');
INSERT INTO public.battle VALUES (20, 'Битва за Воронеж', '1942-06-28', '1943-01-25', 'Воронеж', 'освобождение города', 'фронтовая');
INSERT INTO public.battle VALUES (21, 'Керченско-Эльтигенская операция', '1943-10-31', '1943-12-11', 'Керчь', 'плацдарм для Крыма', 'тактическая');
INSERT INTO public.battle VALUES (22, 'Балатонская операция', '1945-03-06', '1945-03-15', 'Венгрия', 'отражение контрудара', 'стратегическая');
INSERT INTO public.battle VALUES (23, 'Восточно-Прусская операция', '1945-01-13', '1945-04-25', 'Кёнигсберг', 'ликвидация группировки', 'стратегическая');
INSERT INTO public.battle VALUES (24, 'Маньчжурская операция', '1945-08-09', '1945-09-02', 'Маньчжурия', 'разгром Квантунской армии', 'стратегическая');
INSERT INTO public.battle VALUES (25, 'Битва за Кавказ', '1942-07-25', '1943-10-09', 'Кавказ', 'срыв планов Германии по захвату нефтяных районов', 'стратегическая');
INSERT INTO public.battle VALUES (26, 'Оборона Тулы', '1941-10-24', '1941-12-05', 'Тула', 'срыв плана окружения Москвы', 'фронтовая');
INSERT INTO public.battle VALUES (27, 'Пражская операция', '1945-05-06', '1945-05-11', 'Прага', 'освобождение Чехословакии', 'фронтовая');
INSERT INTO public.battle VALUES (28, 'Битва при Дебрецене', '1944-10-06', '1944-10-29', 'Венгрия', 'прорыв к Будапешту', 'тактическая');


--
-- Data for Name: battle_enemy_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle_enemy_unit VALUES (25, 12);
INSERT INTO public.battle_enemy_unit VALUES (22, 12);
INSERT INTO public.battle_enemy_unit VALUES (27, 25);
INSERT INTO public.battle_enemy_unit VALUES (3, 19);
INSERT INTO public.battle_enemy_unit VALUES (8, 17);
INSERT INTO public.battle_enemy_unit VALUES (17, 35);
INSERT INTO public.battle_enemy_unit VALUES (6, 35);
INSERT INTO public.battle_enemy_unit VALUES (28, 28);
INSERT INTO public.battle_enemy_unit VALUES (10, 28);
INSERT INTO public.battle_enemy_unit VALUES (7, 6);
INSERT INTO public.battle_enemy_unit VALUES (3, 31);
INSERT INTO public.battle_enemy_unit VALUES (17, 32);
INSERT INTO public.battle_enemy_unit VALUES (6, 32);
INSERT INTO public.battle_enemy_unit VALUES (3, 5);
INSERT INTO public.battle_enemy_unit VALUES (25, 7);
INSERT INTO public.battle_enemy_unit VALUES (21, 7);
INSERT INTO public.battle_enemy_unit VALUES (26, 11);
INSERT INTO public.battle_enemy_unit VALUES (14, 11);
INSERT INTO public.battle_enemy_unit VALUES (2, 11);
INSERT INTO public.battle_enemy_unit VALUES (18, 2);
INSERT INTO public.battle_enemy_unit VALUES (16, 2);
INSERT INTO public.battle_enemy_unit VALUES (6, 2);
INSERT INTO public.battle_enemy_unit VALUES (4, 33);
INSERT INTO public.battle_enemy_unit VALUES (16, 30);
INSERT INTO public.battle_enemy_unit VALUES (6, 30);
INSERT INTO public.battle_enemy_unit VALUES (18, 37);
INSERT INTO public.battle_enemy_unit VALUES (6, 37);
INSERT INTO public.battle_enemy_unit VALUES (28, 22);
INSERT INTO public.battle_enemy_unit VALUES (13, 22);
INSERT INTO public.battle_enemy_unit VALUES (3, 23);
INSERT INTO public.battle_enemy_unit VALUES (11, 4);
INSERT INTO public.battle_enemy_unit VALUES (26, 9);
INSERT INTO public.battle_enemy_unit VALUES (25, 9);
INSERT INTO public.battle_enemy_unit VALUES (14, 9);
INSERT INTO public.battle_enemy_unit VALUES (13, 9);
INSERT INTO public.battle_enemy_unit VALUES (4, 9);
INSERT INTO public.battle_enemy_unit VALUES (2, 9);
INSERT INTO public.battle_enemy_unit VALUES (17, 16);
INSERT INTO public.battle_enemy_unit VALUES (4, 16);
INSERT INTO public.battle_enemy_unit VALUES (20, 15);
INSERT INTO public.battle_enemy_unit VALUES (9, 15);
INSERT INTO public.battle_enemy_unit VALUES (4, 15);
INSERT INTO public.battle_enemy_unit VALUES (26, 8);
INSERT INTO public.battle_enemy_unit VALUES (2, 8);
INSERT INTO public.battle_enemy_unit VALUES (3, 24);
INSERT INTO public.battle_enemy_unit VALUES (5, 27);
INSERT INTO public.battle_enemy_unit VALUES (1, 27);
INSERT INTO public.battle_enemy_unit VALUES (23, 10);
INSERT INTO public.battle_enemy_unit VALUES (22, 29);
INSERT INTO public.battle_enemy_unit VALUES (19, 29);
INSERT INTO public.battle_enemy_unit VALUES (15, 29);
INSERT INTO public.battle_enemy_unit VALUES (7, 18);
INSERT INTO public.battle_enemy_unit VALUES (28, 20);
INSERT INTO public.battle_enemy_unit VALUES (20, 20);
INSERT INTO public.battle_enemy_unit VALUES (13, 20);
INSERT INTO public.battle_enemy_unit VALUES (10, 20);
INSERT INTO public.battle_enemy_unit VALUES (3, 20);
INSERT INTO public.battle_enemy_unit VALUES (12, 36);
INSERT INTO public.battle_enemy_unit VALUES (16, 21);
INSERT INTO public.battle_enemy_unit VALUES (6, 21);
INSERT INTO public.battle_enemy_unit VALUES (3, 13);
INSERT INTO public.battle_enemy_unit VALUES (11, 34);
INSERT INTO public.battle_enemy_unit VALUES (8, 34);
INSERT INTO public.battle_enemy_unit VALUES (5, 34);
INSERT INTO public.battle_enemy_unit VALUES (4, 34);
INSERT INTO public.battle_enemy_unit VALUES (2, 34);
INSERT INTO public.battle_enemy_unit VALUES (8, 26);
INSERT INTO public.battle_enemy_unit VALUES (3, 14);
INSERT INTO public.battle_enemy_unit VALUES (21, 1);
INSERT INTO public.battle_enemy_unit VALUES (24, 3);


--
-- Data for Name: battle_military_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle_military_unit VALUES (20, 27);
INSERT INTO public.battle_military_unit VALUES (9, 43);
INSERT INTO public.battle_military_unit VALUES (20, 26);
INSERT INTO public.battle_military_unit VALUES (14, 4);
INSERT INTO public.battle_military_unit VALUES (4, 30);
INSERT INTO public.battle_military_unit VALUES (8, 39);
INSERT INTO public.battle_military_unit VALUES (10, 47);
INSERT INTO public.battle_military_unit VALUES (22, 48);
INSERT INTO public.battle_military_unit VALUES (15, 41);
INSERT INTO public.battle_military_unit VALUES (6, 13);
INSERT INTO public.battle_military_unit VALUES (18, 13);
INSERT INTO public.battle_military_unit VALUES (20, 33);
INSERT INTO public.battle_military_unit VALUES (12, 11);
INSERT INTO public.battle_military_unit VALUES (3, 30);
INSERT INTO public.battle_military_unit VALUES (24, 51);
INSERT INTO public.battle_military_unit VALUES (3, 28);
INSERT INTO public.battle_military_unit VALUES (16, 16);
INSERT INTO public.battle_military_unit VALUES (24, 50);
INSERT INTO public.battle_military_unit VALUES (23, 45);
INSERT INTO public.battle_military_unit VALUES (1, 3);
INSERT INTO public.battle_military_unit VALUES (8, 46);
INSERT INTO public.battle_military_unit VALUES (12, 17);
INSERT INTO public.battle_military_unit VALUES (23, 44);
INSERT INTO public.battle_military_unit VALUES (12, 12);
INSERT INTO public.battle_military_unit VALUES (18, 34);
INSERT INTO public.battle_military_unit VALUES (28, 47);
INSERT INTO public.battle_military_unit VALUES (15, 36);
INSERT INTO public.battle_military_unit VALUES (4, 36);
INSERT INTO public.battle_military_unit VALUES (5, 43);
INSERT INTO public.battle_military_unit VALUES (17, 10);
INSERT INTO public.battle_military_unit VALUES (5, 45);
INSERT INTO public.battle_military_unit VALUES (5, 49);
INSERT INTO public.battle_military_unit VALUES (8, 52);
INSERT INTO public.battle_military_unit VALUES (5, 44);
INSERT INTO public.battle_military_unit VALUES (8, 32);
INSERT INTO public.battle_military_unit VALUES (1, 1);
INSERT INTO public.battle_military_unit VALUES (27, 47);
INSERT INTO public.battle_military_unit VALUES (21, 23);
INSERT INTO public.battle_military_unit VALUES (3, 29);
INSERT INTO public.battle_military_unit VALUES (27, 46);
INSERT INTO public.battle_military_unit VALUES (25, 21);
INSERT INTO public.battle_military_unit VALUES (9, 52);
INSERT INTO public.battle_military_unit VALUES (27, 42);
INSERT INTO public.battle_military_unit VALUES (18, 35);
INSERT INTO public.battle_military_unit VALUES (18, 14);
INSERT INTO public.battle_military_unit VALUES (27, 41);
INSERT INTO public.battle_military_unit VALUES (14, 5);
INSERT INTO public.battle_military_unit VALUES (6, 14);
INSERT INTO public.battle_military_unit VALUES (19, 46);
INSERT INTO public.battle_military_unit VALUES (7, 19);
INSERT INTO public.battle_military_unit VALUES (26, 6);
INSERT INTO public.battle_military_unit VALUES (5, 39);
INSERT INTO public.battle_military_unit VALUES (1, 2);
INSERT INTO public.battle_military_unit VALUES (19, 47);
INSERT INTO public.battle_military_unit VALUES (28, 42);
INSERT INTO public.battle_military_unit VALUES (26, 8);
INSERT INTO public.battle_military_unit VALUES (17, 9);
INSERT INTO public.battle_military_unit VALUES (9, 46);
INSERT INTO public.battle_military_unit VALUES (2, 4);
INSERT INTO public.battle_military_unit VALUES (15, 33);
INSERT INTO public.battle_military_unit VALUES (3, 32);
INSERT INTO public.battle_military_unit VALUES (11, 7);
INSERT INTO public.battle_military_unit VALUES (8, 41);
INSERT INTO public.battle_military_unit VALUES (13, 25);
INSERT INTO public.battle_military_unit VALUES (2, 6);
INSERT INTO public.battle_military_unit VALUES (7, 18);
INSERT INTO public.battle_military_unit VALUES (16, 15);
INSERT INTO public.battle_military_unit VALUES (23, 40);
INSERT INTO public.battle_military_unit VALUES (10, 42);
INSERT INTO public.battle_military_unit VALUES (22, 38);
INSERT INTO public.battle_military_unit VALUES (13, 24);
INSERT INTO public.battle_military_unit VALUES (8, 45);
INSERT INTO public.battle_military_unit VALUES (3, 33);
INSERT INTO public.battle_military_unit VALUES (8, 43);
INSERT INTO public.battle_military_unit VALUES (3, 31);
INSERT INTO public.battle_military_unit VALUES (21, 21);
INSERT INTO public.battle_military_unit VALUES (15, 38);
INSERT INTO public.battle_military_unit VALUES (10, 48);
INSERT INTO public.battle_military_unit VALUES (7, 20);
INSERT INTO public.battle_military_unit VALUES (5, 40);
INSERT INTO public.battle_military_unit VALUES (25, 22);
INSERT INTO public.battle_military_unit VALUES (11, 6);
INSERT INTO public.battle_military_unit VALUES (27, 36);
INSERT INTO public.battle_military_unit VALUES (4, 37);


--
-- Data for Name: enemy_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (1, '98-я пехотная дивизия', '1939-09-18', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (2, '18-я армия', '1939-11-04', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (3, 'Квантунская армия', '1919-04-12', '1945-09-17');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (4, '3-я танковая армия', '1942-01-01', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (5, '16-я танковая дивизия', '1940-11-01', '1943-02-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (6, '132-я пехотная дивизия', '1940-09-21', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (7, '17-я армия', '1940-12-20', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (8, '4-я танковая дивизия', '1938-11-10', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (9, '3-я танковая дивизия', '1935-10-15', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (10, '5-я танковая дивизия', '1938-11-24', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (11, '17-я танковая дивизия', '1940-11-01', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (12, '1-я горная дивизия', '1938-04-09', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (13, '76-я пехотная дивизия', '1939-08-26', '1943-02-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (14, '94-я пехотная дивизия', '1939-09-18', '1943-02-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (15, '4-я танковая армия', '1942-01-01', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (16, '3-я танковая дивизия СС «Тотенкопф»', '1939-10-16', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (17, '11-я добровольческая моторизованная дивизия СС «Нордланд»', '1943-03-22', '1945-05-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (18, '50-я пехотная дивизия', '1939-08-26', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (19, '100-я лёгкая (егерская) дивизия', '1940-12-10', '1943-02-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (20, '6-я армия', '1939-10-10', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (21, '61-я пехотная дивизия', '1939-08-08', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (22, '23-я танковая дивизия', '1941-09-21', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (23, '24-я танковая дивизия', '1941-11-28', '1943-02-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (24, '44-я пехотная дивизия', '1938-04-01', '1943-02-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (25, '1-я танковая армия', '1941-10-25', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (26, '9-я парашютная дивизия', '1945-03-17', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (27, '45-я пехотная дивизия', '1938-04-01', NULL);
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (28, '13-я танковая дивизия', '1940-10-09', '1945-02-13');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (29, '5-я танковая дивизия СС «Викинг»', '1940-12-01', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (30, '217-я пехотная дивизия', '1939-08-26', '1943-11-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (31, '14-я танковая дивизия', '1940-08-15', '1943-02-02');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (32, '16-я армия', '1939-10-22', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (33, '2-я танковая дивизия СС «Дас Райх»', '1939-10-01', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (34, '9-я армия', '1940-05-15', '1945-05-01');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (35, '12-я пехотная дивизия', '1935-10-15', NULL);
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (36, '6-я горная дивизия', '1940-06-01', '1945-05-08');
INSERT INTO public.enemy_unit (id, unit_name, formation_date, destruction_date) VALUES (37, '227-я пехотная дивизия', '1939-08-26', '1945-04-16');


--
-- Data for Name: equipment; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.equipment VALUES (1, 8, 'оружие', 'Винтовка Мосина обр. 1891/30 гг.', 1200, '1941-09-20');
INSERT INTO public.equipment VALUES (2, 8, 'боеприпасы', 'Патроны 7,62×54R', 120000, '1941-09-20');
INSERT INTO public.equipment VALUES (3, 8, 'оружие', 'Пистолет ТТ обр. 1933 г.', 80, '1941-10-15');
INSERT INTO public.equipment VALUES (4, 8, 'медицина', 'Сумка санитарная войсковая', 35, '1944-05-10');
INSERT INTO public.equipment VALUES (5, 8, 'оптика', 'Бинокль полевой 6×30', 60, '1941-10-15');
INSERT INTO public.equipment VALUES (6, 17, 'оружие', 'Винтовка Мосина обр. 1891/30 гг.', 600, '1941-07-20');
INSERT INTO public.equipment VALUES (7, 17, 'оптика', 'Бинокль полевой 6×30', 40, '1943-06-15');
INSERT INTO public.equipment VALUES (8, 17, 'оружие', 'Пистолет-пулемёт ППШ-41', 80, '1942-01-15');
INSERT INTO public.equipment VALUES (9, 18, 'оружие', 'Винтовка Мосина обр. 1891/30 гг.', 900, '1941-11-10');
INSERT INTO public.equipment VALUES (10, 18, 'связь', 'Полевой телефонный аппарат УНА-Ф-31', 40, '1941-11-10');
INSERT INTO public.equipment VALUES (11, 19, 'оружие', 'Пистолет-пулемёт ППШ-41', 120, '1942-04-05');
INSERT INTO public.equipment VALUES (12, 19, 'боеприпасы', 'Патроны 7,62×25 мм ТТ', 50000, '1942-04-05');
INSERT INTO public.equipment VALUES (13, 19, 'оружие', 'Винтовка Мосина обр. 1891/30 гг.', 500, '1941-11-15');
INSERT INTO public.equipment VALUES (14, 20, 'оружие', 'Винтовка Мосина обр. 1891/30 гг.', 350, '1942-02-01');
INSERT INTO public.equipment VALUES (15, 20, 'оптика', 'Бинокль полевой 6×30', 25, '1942-02-01');
INSERT INTO public.equipment VALUES (16, 13, 'связь', 'Полевой телефонный аппарат УНА-Ф-42', 30, '1942-11-01');
INSERT INTO public.equipment VALUES (17, 27, 'артиллерия', '76-мм дивизионная пушка ЗИС-3 обр. 1942 г.', 36, '1942-10-10');
INSERT INTO public.equipment VALUES (18, 27, 'миномёты', '82-мм батальонный миномёт обр. 1937 г.', 48, '1942-10-10');
INSERT INTO public.equipment VALUES (19, 27, 'оптика', 'Бинокль полевой 6×30', 80, '1942-10-10');
INSERT INTO public.equipment VALUES (20, 28, 'оружие', 'Винтовка Мосина обр. 1891/30 гг.', 1800, '1942-10-10');
INSERT INTO public.equipment VALUES (21, 28, 'оружие', 'Пистолет-пулемёт ППШ-41', 650, '1942-10-10');
INSERT INTO public.equipment VALUES (22, 28, 'боеприпасы', 'Патроны 7,62×25 мм ТТ', 200000, '1942-10-10');
INSERT INTO public.equipment VALUES (23, 29, 'оружие', 'Винтовка Мосина обр. 1891/30 гг.', 1900, '1942-07-05');
INSERT INTO public.equipment VALUES (24, 29, 'боеприпасы', 'Патроны 7,62×54R', 240000, '1942-07-05');
INSERT INTO public.equipment VALUES (25, 31, 'самолёты', 'Штурмовик Ил-2', 90, '1942-09-01');
INSERT INTO public.equipment VALUES (26, 31, 'самолёты', 'Истребитель Як-1', 70, '1942-09-01');
INSERT INTO public.equipment VALUES (27, 31, 'авиационные боеприпасы', 'Авиабомба ФАБ-100', 3000, '1942-09-01');
INSERT INTO public.equipment VALUES (28, 31, 'лётное снаряжение', 'Шлемофон лётный', 100, '1942-09-01');
INSERT INTO public.equipment VALUES (29, 32, 'самолёты', 'Штурмовик Ил-2', 80, '1943-02-01');
INSERT INTO public.equipment VALUES (30, 32, 'самолёты', 'Истребитель Як-1', 60, '1943-02-01');
INSERT INTO public.equipment VALUES (31, 32, 'лётное снаряжение', 'Шлемофон лётный', 90, '1945-03-25');
INSERT INTO public.equipment VALUES (32, 33, 'самолёты', 'Пикирующий бомбардировщик Пе-2', 50, '1943-08-01');
INSERT INTO public.equipment VALUES (33, 33, 'самолёты', 'Истребитель Ла-5', 80, '1943-08-01');
INSERT INTO public.equipment VALUES (34, 33, 'авиационные боеприпасы', 'Авиабомба ФАБ-100', 2400, '1943-08-01');
INSERT INTO public.equipment VALUES (35, 33, 'лётное снаряжение', 'Шлемофон лётный', 80, '1943-08-01');
INSERT INTO public.equipment VALUES (36, 34, 'медицина', 'Сумка санитарная войсковая', 45, '1942-12-31');
INSERT INTO public.equipment VALUES (37, 34, 'связь', 'Полевой телефонный аппарат УНА-Ф-42', 20, '1942-12-01');
INSERT INTO public.equipment VALUES (38, 36, 'оптика', 'Бинокль полевой 6×30', 140, '1945-01-24');
INSERT INTO public.equipment VALUES (39, 36, 'оружие', 'Пистолет-пулемёт ППШ-41', 420, '1945-01-24');
INSERT INTO public.equipment VALUES (40, 37, 'артиллерия', '76-мм дивизионная пушка ЗИС-3 обр. 1942 г.', 60, '1943-05-01');
INSERT INTO public.equipment VALUES (41, 37, 'оптика', 'Бинокль полевой 6×30', 90, '1943-05-01');
INSERT INTO public.equipment VALUES (42, 41, 'танки', 'Средний танк Т-34-76', 130, '1943-05-20');
INSERT INTO public.equipment VALUES (43, 41, 'танки', 'Средний танк Т-34-85', 90, '1944-10-01');
INSERT INTO public.equipment VALUES (44, 41, 'танковое снаряжение', 'Шлемофон танковый', 130, '1944-10-01');
INSERT INTO public.equipment VALUES (45, 41, 'оптика', 'Бинокль полевой 6×30', 80, '1945-02-01');
INSERT INTO public.equipment VALUES (46, 42, 'танки', 'Средний танк Т-34-85', 140, '1944-11-01');
INSERT INTO public.equipment VALUES (47, 43, 'инженерное', 'Малая пехотная лопата МПЛ-50', 2500, '1944-10-23');
INSERT INTO public.equipment VALUES (48, 43, 'инженерное', 'Ножницы для резки проволоки', 120, '1944-10-23');
INSERT INTO public.equipment VALUES (49, 49, 'самолёты', 'Истребитель Як-9', 90, '1944-06-01');
INSERT INTO public.equipment VALUES (50, 49, 'самолёты', 'Штурмовик Ил-2', 80, '1944-06-01');
INSERT INTO public.equipment VALUES (51, 49, 'лётное снаряжение', 'Шлемофон лётный', 100, '1944-06-01');
INSERT INTO public.equipment VALUES (52, 52, 'танки', 'Средний танк Т-34-85', 120, '1944-12-01');
INSERT INTO public.equipment VALUES (53, 52, 'танковое снаряжение', 'Шлемофон танковый', 150, '1944-12-01');
INSERT INTO public.equipment VALUES (54, 23, 'оптика', 'Бинокль полевой 6×30', 30, '1943-11-15');


--
-- Data for Name: equipment_assignment; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.equipment_assignment VALUES (1, 13, 1, '1941-09-25', 1);
INSERT INTO public.equipment_assignment VALUES (2, 13, 2, '1941-09-25', 120);
INSERT INTO public.equipment_assignment VALUES (3, 15, 3, '1941-10-16', 1);
INSERT INTO public.equipment_assignment VALUES (4, 11, 5, '1941-11-01', 1);
INSERT INTO public.equipment_assignment VALUES (5, 12, 4, '1944-05-12', 1);
INSERT INTO public.equipment_assignment VALUES (6, 18, 6, '1941-07-21', 1);
INSERT INTO public.equipment_assignment VALUES (7, 18, 8, '1942-01-16', 1);
INSERT INTO public.equipment_assignment VALUES (8, 20, 7, '1943-06-20', 1);
INSERT INTO public.equipment_assignment VALUES (9, 228, 10, '1941-11-12', 1);
INSERT INTO public.equipment_assignment VALUES (10, 75, 13, '1942-04-06', 1);
INSERT INTO public.equipment_assignment VALUES (11, 76, 11, '1942-04-27', 1);
INSERT INTO public.equipment_assignment VALUES (12, 76, 12, '1942-04-27', 213);
INSERT INTO public.equipment_assignment VALUES (13, 79, 14, '1942-02-10', 1);
INSERT INTO public.equipment_assignment VALUES (14, 221, 14, '1942-03-01', 1);
INSERT INTO public.equipment_assignment VALUES (15, 243, 16, '1942-11-02', 1);
INSERT INTO public.equipment_assignment VALUES (16, 224, 19, '1942-10-14', 1);
INSERT INTO public.equipment_assignment VALUES (17, 212, 21, '1942-10-11', 1);
INSERT INTO public.equipment_assignment VALUES (18, 212, 22, '1942-10-11', 213);
INSERT INTO public.equipment_assignment VALUES (19, 213, 23, '1942-07-06', 1);
INSERT INTO public.equipment_assignment VALUES (20, 213, 24, '1942-07-06', 120);
INSERT INTO public.equipment_assignment VALUES (21, 214, 23, '1942-12-21', 1);
INSERT INTO public.equipment_assignment VALUES (22, 214, 24, '1942-12-21', 120);
INSERT INTO public.equipment_assignment VALUES (23, 187, 28, '1942-09-20', 1);
INSERT INTO public.equipment_assignment VALUES (24, 188, 28, '1942-09-20', 1);
INSERT INTO public.equipment_assignment VALUES (25, 189, 31, '1945-03-27', 1);
INSERT INTO public.equipment_assignment VALUES (26, 190, 35, '1943-08-18', 1);
INSERT INTO public.equipment_assignment VALUES (27, 215, 36, '1943-01-02', 1);
INSERT INTO public.equipment_assignment VALUES (28, 216, 38, '1945-01-25', 1);
INSERT INTO public.equipment_assignment VALUES (29, 217, 41, '1943-05-02', 1);
INSERT INTO public.equipment_assignment VALUES (30, 233, 44, '1945-02-17', 1);
INSERT INTO public.equipment_assignment VALUES (31, 232, 45, '1945-02-06', 1);
INSERT INTO public.equipment_assignment VALUES (32, 236, 47, '1944-10-24', 1);
INSERT INTO public.equipment_assignment VALUES (33, 239, 54, '1943-11-25', 1);


--
-- Data for Name: equipment_audit; Type: TABLE DATA; Schema: public; Owner: postgres
--



--
-- Data for Name: medal; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.medal VALUES (1, 'Медаль «За отвагу»', '1938-10-17', 'За личное мужество при исполнении воинского долга');
INSERT INTO public.medal VALUES (2, 'Медаль «За оборону Москвы»', '1944-05-01', 'Участникам обороны Москвы');
INSERT INTO public.medal VALUES (3, 'Орден Красной Звезды', '1930-04-06', 'За заслуги в обороне СССР и обеспечение государственной безопасности');
INSERT INTO public.medal VALUES (4, 'Медаль «За оборону Сталинграда»', '1942-12-22', 'Участникам обороны Сталинграда');
INSERT INTO public.medal VALUES (5, 'Медаль «За взятие Берлина»', '1945-06-09', 'Участникам штурма и взятия Берлина');
INSERT INTO public.medal VALUES (6, 'Медаль «За оборону Советского Заполярья»', '1944-12-05', 'Участникам обороны Советского Заполярья');
INSERT INTO public.medal VALUES (7, 'Медаль «За боевые заслуги»', '1938-10-17', 'За действия, способствовавшие выполнению боевой задачи');
INSERT INTO public.medal VALUES (8, 'Медаль «За победу над Германией в Великой Отечественной войне 1941–1945 гг.»', '1945-05-09', 'Участникам войны против Германии и её союзников');
INSERT INTO public.medal VALUES (9, 'Медаль «За победу над Японией»', '1945-09-30', 'За участие в войне против Японии в 1945 году');
INSERT INTO public.medal VALUES (10, 'Медаль «Золотая Звезда»', '1939-08-01', 'Знак отличия Героя Советского Союза');
INSERT INTO public.medal VALUES (11, 'Орден Красного Знамени', '1924-08-01', 'За храбрость и самоотверженность в боевой обстановке');


--
-- Data for Name: military_service; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.military_service VALUES (1, 244, 1, '1941-06-05', '1942-01-15');
INSERT INTO public.military_service VALUES (2, 2, 1, '1941-04-22', '1941-09-20');
INSERT INTO public.military_service VALUES (3, 3, 1, '1941-05-31', '1941-06-30');
INSERT INTO public.military_service VALUES (4, 4, 2, '1941-03-17', '1941-07-29');
INSERT INTO public.military_service VALUES (5, 5, 2, '1941-03-23', '1942-01-15');
INSERT INTO public.military_service VALUES (6, 180, 3, '1941-03-09', '1941-07-24');
INSERT INTO public.military_service VALUES (7, 181, 3, '1941-04-21', '1941-07-16');
INSERT INTO public.military_service VALUES (8, 244, 3, '1941-04-23', '1941-06-29');
INSERT INTO public.military_service VALUES (9, 9, 4, '1941-03-29', '1941-08-03');
INSERT INTO public.military_service VALUES (10, 10, 4, '1941-03-01', '1941-08-04');
INSERT INTO public.military_service VALUES (11, 11, 8, '1941-10-30', '1942-05-03');
INSERT INTO public.military_service VALUES (12, 12, 8, '1944-05-05', '1944-10-23');
INSERT INTO public.military_service VALUES (13, 13, 8, '1941-09-24', '1941-12-13');
INSERT INTO public.military_service VALUES (14, 14, 8, '1941-09-12', '1942-01-09');
INSERT INTO public.military_service VALUES (15, 15, 8, '1941-07-31', '1942-02-10');
INSERT INTO public.military_service VALUES (16, 16, 15, '1941-05-28', '1941-09-01');
INSERT INTO public.military_service VALUES (17, 17, 16, '1941-06-22', '1942-01-27');
INSERT INTO public.military_service VALUES (18, 18, 17, '1941-07-13', '1942-02-06');
INSERT INTO public.military_service VALUES (19, 19, 17, '1941-07-29', '1942-05-30');
INSERT INTO public.military_service VALUES (20, 20, 17, '1943-06-15', '1943-11-19');
INSERT INTO public.military_service VALUES (21, 21, 17, '1944-04-21', '1944-06-01');
INSERT INTO public.military_service VALUES (22, 22, 17, '1942-12-15', '1943-09-23');
INSERT INTO public.military_service VALUES (23, 225, 18, '1942-03-26', '1942-05-22');
INSERT INTO public.military_service VALUES (24, 225, 19, '1942-04-19', '1942-06-22');
INSERT INTO public.military_service VALUES (25, 226, 19, '1941-11-07', '1941-12-03');
INSERT INTO public.military_service VALUES (26, 220, 20, '1942-04-13', '1942-07-09');
INSERT INTO public.military_service VALUES (27, 239, 23, '1943-11-24', '1944-02-26');
INSERT INTO public.military_service VALUES (28, 25, 23, '1944-03-01', '1944-11-30');
INSERT INTO public.military_service VALUES (29, 215, 34, '1942-12-31', '1943-03-08');
INSERT INTO public.military_service VALUES (30, 27, 35, '1942-09-30', '1943-03-13');
INSERT INTO public.military_service VALUES (31, 217, 37, '1943-04-21', '1943-10-15');
INSERT INTO public.military_service VALUES (32, 29, 37, '1943-06-11', '1944-02-25');
INSERT INTO public.military_service VALUES (33, 30, 39, '1944-11-21', '1945-05-04');
INSERT INTO public.military_service VALUES (34, 240, 40, '1944-12-26', '1945-04-30');
INSERT INTO public.military_service VALUES (35, 32, 50, '1945-08-10', '1945-08-16');
INSERT INTO public.military_service VALUES (36, 33, 51, '1945-08-08', '1945-09-02');
INSERT INTO public.military_service VALUES (37, 34, 51, '1945-08-07', '1945-09-02');
INSERT INTO public.military_service VALUES (38, 35, 52, '1945-01-06', '1945-02-11');
INSERT INTO public.military_service VALUES (39, 36, 52, '1944-12-28', '1945-03-03');
INSERT INTO public.military_service VALUES (40, 37, 52, '1945-02-19', '1945-04-30');
INSERT INTO public.military_service VALUES (41, 38, 52, '1945-02-27', '1945-04-30');
INSERT INTO public.military_service VALUES (42, 39, 52, '1945-01-08', '1945-01-22');
INSERT INTO public.military_service VALUES (43, 14, 6, '1942-03-01', '1942-07-08');
INSERT INTO public.military_service VALUES (44, 15, 6, '1942-10-09', '1943-05-06');
INSERT INTO public.military_service VALUES (45, 40, 6, '1941-08-26', '1942-02-18');
INSERT INTO public.military_service VALUES (46, 41, 6, '1941-11-28', '1941-12-11');
INSERT INTO public.military_service VALUES (47, 42, 6, '1941-09-06', '1942-03-05');
INSERT INTO public.military_service VALUES (48, 43, 7, '1941-11-18', '1942-11-01');
INSERT INTO public.military_service VALUES (49, 223, 7, '1941-12-18', '1942-01-22');
INSERT INTO public.military_service VALUES (50, 45, 7, '1942-11-17', '1943-03-19');
INSERT INTO public.military_service VALUES (51, 46, 9, '1941-09-29', '1942-10-16');
INSERT INTO public.military_service VALUES (52, 47, 9, '1941-12-06', '1942-06-07');
INSERT INTO public.military_service VALUES (53, 48, 9, '1943-05-24', '1944-01-16');
INSERT INTO public.military_service VALUES (54, 49, 9, '1942-07-24', '1943-06-18');
INSERT INTO public.military_service VALUES (55, 50, 9, '1942-12-10', '1943-09-10');
INSERT INTO public.military_service VALUES (56, 51, 10, '1941-07-01', '1941-07-02');
INSERT INTO public.military_service VALUES (57, 52, 10, '1941-10-28', '1942-06-10');
INSERT INTO public.military_service VALUES (58, 53, 10, '1941-10-26', '1942-10-02');
INSERT INTO public.military_service VALUES (59, 54, 10, '1941-11-24', '1942-09-13');
INSERT INTO public.military_service VALUES (60, 48, 10, '1942-12-21', '1943-10-03');
INSERT INTO public.military_service VALUES (61, 55, 11, '1941-11-29', '1942-06-07');
INSERT INTO public.military_service VALUES (62, 56, 11, '1941-09-16', '1942-07-05');
INSERT INTO public.military_service VALUES (63, 57, 11, '1941-09-26', '1942-05-28');
INSERT INTO public.military_service VALUES (64, 243, 13, '1942-10-26', '1943-03-21');
INSERT INTO public.military_service VALUES (65, 59, 13, '1941-10-10', '1942-05-28');
INSERT INTO public.military_service VALUES (66, 60, 13, '1941-10-02', '1941-12-18');
INSERT INTO public.military_service VALUES (67, 61, 13, '1941-10-06', '1942-02-27');
INSERT INTO public.military_service VALUES (68, 62, 13, '1942-06-29', '1943-03-12');
INSERT INTO public.military_service VALUES (69, 234, 14, '1941-09-03', '1942-03-06');
INSERT INTO public.military_service VALUES (70, 57, 14, '1941-06-21', '1942-02-12');
INSERT INTO public.military_service VALUES (71, 64, 14, '1941-12-15', '1942-06-20');
INSERT INTO public.military_service VALUES (72, 65, 15, '1940-02-19', '1941-09-14');
INSERT INTO public.military_service VALUES (73, 66, 16, '1941-06-07', '1942-01-28');
INSERT INTO public.military_service VALUES (74, 67, 16, '1941-07-12', '1941-08-29');
INSERT INTO public.military_service VALUES (75, 68, 16, '1941-06-25', '1942-04-05');
INSERT INTO public.military_service VALUES (76, 69, 16, '1941-06-28', '1941-12-22');
INSERT INTO public.military_service VALUES (77, 226, 18, '1942-01-08', '1942-06-29');
INSERT INTO public.military_service VALUES (78, 227, 18, '1942-01-06', '1942-04-29');
INSERT INTO public.military_service VALUES (79, 72, 18, '1941-10-10', '1942-04-11');
INSERT INTO public.military_service VALUES (80, 228, 18, '1941-11-09', '1942-03-13');
INSERT INTO public.military_service VALUES (81, 228, 19, '1941-11-30', '1942-04-03');
INSERT INTO public.military_service VALUES (82, 75, 19, '1942-04-05', '1942-07-01');
INSERT INTO public.military_service VALUES (83, 76, 19, '1942-04-26', '1942-06-25');
INSERT INTO public.military_service VALUES (84, 222, 20, '1942-03-19', '1942-08-12');
INSERT INTO public.military_service VALUES (85, 78, 20, '1941-11-13', '1942-05-03');
INSERT INTO public.military_service VALUES (86, 79, 20, '1942-02-08', '1942-05-09');
INSERT INTO public.military_service VALUES (87, 221, 20, '1942-02-26', '1942-05-05');
INSERT INTO public.military_service VALUES (88, 81, 21, '1941-06-04', '1941-09-02');
INSERT INTO public.military_service VALUES (89, 45, 21, '1941-06-09', '1941-11-11');
INSERT INTO public.military_service VALUES (90, 82, 22, '1941-10-01', '1941-12-01');
INSERT INTO public.military_service VALUES (91, 83, 22, '1941-12-01', '1942-07-01');
INSERT INTO public.military_service VALUES (92, 84, 22, '1942-07-01', '1943-01-01');
INSERT INTO public.military_service VALUES (93, 85, 22, '1943-05-03', '1943-09-30');
INSERT INTO public.military_service VALUES (94, 86, 23, '1944-07-22', '1945-03-29');
INSERT INTO public.military_service VALUES (95, 87, 23, '1943-11-15', '1944-06-16');
INSERT INTO public.military_service VALUES (96, 88, 23, '1943-12-12', '1944-09-13');
INSERT INTO public.military_service VALUES (97, 89, 24, '1941-10-04', '1942-04-29');
INSERT INTO public.military_service VALUES (98, 90, 24, '1942-04-02', '1942-06-28');
INSERT INTO public.military_service VALUES (99, 91, 25, '1941-11-21', '1942-09-05');
INSERT INTO public.military_service VALUES (100, 92, 25, '1942-01-03', '1942-07-31');
INSERT INTO public.military_service VALUES (101, 93, 25, '1941-11-14', '1942-10-08');
INSERT INTO public.military_service VALUES (102, 218, 26, '1942-10-09', '1943-03-31');
INSERT INTO public.military_service VALUES (103, 242, 26, '1943-01-08', '1943-05-10');
INSERT INTO public.military_service VALUES (104, 58, 26, '1942-07-07', '1943-03-27');
INSERT INTO public.military_service VALUES (105, 95, 26, '1942-08-03', '1943-04-07');
INSERT INTO public.military_service VALUES (106, 96, 26, '1942-12-08', '1943-05-05');
INSERT INTO public.military_service VALUES (107, 224, 27, '1942-10-13', '1943-02-21');
INSERT INTO public.military_service VALUES (108, 98, 27, '1942-09-11', '1943-06-06');
INSERT INTO public.military_service VALUES (109, 47, 27, '1945-03-01', '1945-05-06');
INSERT INTO public.military_service VALUES (110, 212, 28, '1942-10-08', '1943-02-22');
INSERT INTO public.military_service VALUES (111, 48, 28, '1942-07-14', '1942-08-26');
INSERT INTO public.military_service VALUES (112, 30, 28, '1942-08-02', '1943-01-06');
INSERT INTO public.military_service VALUES (113, 70, 28, '1942-08-21', '1943-03-27');
INSERT INTO public.military_service VALUES (114, 99, 28, '1942-09-25', '1943-02-02');
INSERT INTO public.military_service VALUES (115, 30, 29, '1942-07-24', '1942-11-24');
INSERT INTO public.military_service VALUES (116, 213, 29, '1942-07-04', '1942-12-26');
INSERT INTO public.military_service VALUES (117, 214, 29, '1942-12-20', '1943-04-08');
INSERT INTO public.military_service VALUES (118, 102, 30, '1942-12-03', '1943-03-27');
INSERT INTO public.military_service VALUES (119, 103, 31, '1942-09-10', '1942-11-10');
INSERT INTO public.military_service VALUES (120, 104, 31, '1942-10-17', '1943-02-22');
INSERT INTO public.military_service VALUES (121, 230, 32, '1942-11-07', '1943-02-19');
INSERT INTO public.military_service VALUES (122, 106, 32, '1945-04-12', '1945-04-22');
INSERT INTO public.military_service VALUES (123, 107, 32, '1942-11-27', '1943-05-24');
INSERT INTO public.military_service VALUES (124, 108, 32, '1942-09-27', '1943-05-06');
INSERT INTO public.military_service VALUES (125, 109, 33, '1942-06-19', '1942-12-18');
INSERT INTO public.military_service VALUES (126, 110, 33, '1942-07-31', '1943-04-16');
INSERT INTO public.military_service VALUES (127, 111, 33, '1942-09-23', '1943-04-15');
INSERT INTO public.military_service VALUES (128, 243, 34, '1942-11-25', '1943-08-22');
INSERT INTO public.military_service VALUES (129, 112, 34, '1944-07-17', '1944-10-25');
INSERT INTO public.military_service VALUES (130, 27, 34, '1944-09-28', '1945-03-15');
INSERT INTO public.military_service VALUES (131, 113, 35, '1942-02-08', '1942-10-02');
INSERT INTO public.military_service VALUES (132, 114, 35, '1942-05-13', '1943-03-02');
INSERT INTO public.military_service VALUES (133, 49, 35, '1942-08-06', '1943-02-04');
INSERT INTO public.military_service VALUES (134, 115, 35, '1942-09-06', '1943-07-05');
INSERT INTO public.military_service VALUES (135, 216, 36, '1945-01-24', '1945-05-09');
INSERT INTO public.military_service VALUES (136, 117, 38, '1945-01-03', '1945-03-20');
INSERT INTO public.military_service VALUES (137, 118, 38, '1943-09-06', '1944-06-12');
INSERT INTO public.military_service VALUES (138, 119, 38, '1943-06-18', '1944-06-03');
INSERT INTO public.military_service VALUES (139, 84, 38, '1944-04-07', '1944-10-03');
INSERT INTO public.military_service VALUES (140, 120, 38, '1944-10-22', '1945-04-27');
INSERT INTO public.military_service VALUES (141, 231, 39, '1945-05-06', '1945-05-06');
INSERT INTO public.military_service VALUES (142, 84, 39, '1944-07-30', '1945-02-12');
INSERT INTO public.military_service VALUES (143, 122, 39, '1944-03-28', '1944-07-29');
INSERT INTO public.military_service VALUES (144, 241, 40, '1945-02-17', '1945-04-27');
INSERT INTO public.military_service VALUES (145, 124, 40, '1944-10-26', '1945-04-02');
INSERT INTO public.military_service VALUES (146, 54, 40, '1944-06-12', '1944-12-24');
INSERT INTO public.military_service VALUES (147, 232, 41, '1945-02-05', '1945-05-08');
INSERT INTO public.military_service VALUES (148, 233, 41, '1945-02-16', '1945-05-07');
INSERT INTO public.military_service VALUES (149, 127, 41, '1943-05-14', '1944-03-29');
INSERT INTO public.military_service VALUES (150, 128, 42, '1944-10-23', '1945-05-06');
INSERT INTO public.military_service VALUES (151, 129, 43, '1944-05-14', '1944-09-28');
INSERT INTO public.military_service VALUES (152, 235, 43, '1945-01-29', '1945-02-20');
INSERT INTO public.military_service VALUES (153, 236, 43, '1944-10-23', '1945-04-30');
INSERT INTO public.military_service VALUES (154, 132, 43, '1944-10-30', '1945-02-12');
INSERT INTO public.military_service VALUES (155, 60, 43, '1944-07-05', '1945-03-08');
INSERT INTO public.military_service VALUES (156, 240, 44, '1944-12-30', '1945-03-12');
INSERT INTO public.military_service VALUES (157, 133, 44, '1944-09-15', '1945-03-10');
INSERT INTO public.military_service VALUES (158, 50, 44, '1944-10-07', '1945-04-17');
INSERT INTO public.military_service VALUES (159, 134, 44, '1944-12-14', '1945-03-27');
INSERT INTO public.military_service VALUES (160, 135, 44, '1945-01-19', '1945-05-05');
INSERT INTO public.military_service VALUES (161, 237, 45, '1945-04-10', '1945-05-04');
INSERT INTO public.military_service VALUES (162, 238, 45, '1945-03-29', '1945-04-24');
INSERT INTO public.military_service VALUES (163, 129, 45, '1944-05-23', '1945-02-09');
INSERT INTO public.military_service VALUES (164, 136, 45, '1945-03-28', '1945-04-28');
INSERT INTO public.military_service VALUES (165, 137, 45, '1944-08-26', '1945-04-19');
INSERT INTO public.military_service VALUES (166, 216, 46, '1944-11-29', '1945-01-30');
INSERT INTO public.military_service VALUES (167, 60, 46, '1943-12-07', '1944-07-18');
INSERT INTO public.military_service VALUES (168, 139, 46, '1944-11-11', '1945-05-07');
INSERT INTO public.military_service VALUES (169, 140, 46, '1944-10-30', '1945-04-27');
INSERT INTO public.military_service VALUES (170, 141, 46, '1944-11-10', '1945-05-02');
INSERT INTO public.military_service VALUES (171, 139, 47, '1944-09-11', '1944-12-28');
INSERT INTO public.military_service VALUES (172, 89, 47, '1944-12-15', '1945-05-09');
INSERT INTO public.military_service VALUES (173, 142, 47, '1945-04-21', '1945-05-09');
INSERT INTO public.military_service VALUES (174, 143, 47, '1945-03-20', '1945-05-08');
INSERT INTO public.military_service VALUES (175, 144, 47, '1945-04-09', '1945-05-06');
INSERT INTO public.military_service VALUES (176, 89, 48, '1944-10-19', '1945-02-18');
INSERT INTO public.military_service VALUES (177, 93, 48, '1944-06-19', '1945-01-28');
INSERT INTO public.military_service VALUES (178, 145, 48, '1944-07-25', '1945-05-05');
INSERT INTO public.military_service VALUES (179, 146, 48, '1944-11-22', '1945-03-18');
INSERT INTO public.military_service VALUES (180, 147, 48, '1944-11-04', '1945-04-25');
INSERT INTO public.military_service VALUES (181, 103, 49, '1944-06-01', '1944-07-31');
INSERT INTO public.military_service VALUES (182, 148, 49, '1942-07-03', '1943-01-17');
INSERT INTO public.military_service VALUES (183, 149, 49, '1944-06-21', '1944-12-12');
INSERT INTO public.military_service VALUES (184, 219, 50, '1945-08-05', '1945-08-11');
INSERT INTO public.military_service VALUES (185, 151, 50, '1945-08-10', '1945-09-03');
INSERT INTO public.military_service VALUES (186, 152, 51, '1945-08-18', '1945-09-02');
INSERT INTO public.military_service VALUES (187, 153, 51, '1945-08-11', '1945-08-30');
INSERT INTO public.military_service VALUES (188, 154, 51, '1945-08-11', '1945-08-25');
INSERT INTO public.military_service VALUES (189, 155, 2, '1940-01-31', '1941-07-15');
INSERT INTO public.military_service VALUES (190, 1, 3, '1941-05-10', '1941-06-29');
INSERT INTO public.military_service VALUES (191, 155, 3, '1941-05-04', '1941-06-28');
INSERT INTO public.military_service VALUES (192, 82, 5, '1941-06-25', '1941-07-05');
INSERT INTO public.military_service VALUES (193, 47, 5, '1941-07-06', '1941-08-07');
INSERT INTO public.military_service VALUES (194, 9, 5, '1941-08-08', '1941-09-10');
INSERT INTO public.military_service VALUES (195, 156, 5, '1941-07-22', '1941-10-15');
INSERT INTO public.military_service VALUES (196, 157, 7, '1942-03-06', '1942-11-08');
INSERT INTO public.military_service VALUES (197, 158, 11, '1943-04-17', '1943-09-28');
INSERT INTO public.military_service VALUES (198, 159, 11, '1944-02-15', '1944-11-02');
INSERT INTO public.military_service VALUES (199, 55, 12, '1944-05-22', '1944-08-26');
INSERT INTO public.military_service VALUES (200, 32, 12, '1944-03-16', '1944-09-22');
INSERT INTO public.military_service VALUES (201, 160, 12, '1943-06-08', '1944-01-07');
INSERT INTO public.military_service VALUES (202, 161, 12, '1941-09-16', '1942-01-27');
INSERT INTO public.military_service VALUES (203, 150, 12, '1944-01-28', '1944-10-12');
INSERT INTO public.military_service VALUES (204, 162, 14, '1941-06-26', '1942-07-19');
INSERT INTO public.military_service VALUES (205, 16, 14, '1941-08-15', '1942-05-01');
INSERT INTO public.military_service VALUES (206, 163, 21, '1942-06-14', '1942-11-18');
INSERT INTO public.military_service VALUES (207, 85, 21, '1942-08-26', '1943-06-29');
INSERT INTO public.military_service VALUES (208, 164, 21, '1943-05-22', '1943-09-23');
INSERT INTO public.military_service VALUES (209, 165, 24, '1941-08-25', '1942-04-15');
INSERT INTO public.military_service VALUES (210, 166, 25, '1942-01-03', '1942-09-12');
INSERT INTO public.military_service VALUES (211, 167, 27, '1942-10-15', '1943-09-03');
INSERT INTO public.military_service VALUES (212, 168, 29, '1942-09-14', '1943-03-13');
INSERT INTO public.military_service VALUES (213, 169, 31, '1943-03-27', '1943-08-06');
INSERT INTO public.military_service VALUES (214, 229, 31, '1942-09-27', '1943-03-10');
INSERT INTO public.military_service VALUES (215, 171, 34, '1943-10-12', '1944-04-10');
INSERT INTO public.military_service VALUES (216, 172, 37, '1943-05-08', '1943-11-14');
INSERT INTO public.military_service VALUES (217, 173, 37, '1943-05-01', '1943-11-17');
INSERT INTO public.military_service VALUES (218, 174, 37, '1943-05-10', '1943-10-19');
INSERT INTO public.military_service VALUES (219, 175, 39, '1944-01-29', '1945-02-16');
INSERT INTO public.military_service VALUES (220, 50, 40, '1943-05-20', '1943-12-21');
INSERT INTO public.military_service VALUES (221, 176, 49, '1944-07-14', '1945-01-19');
INSERT INTO public.military_service VALUES (222, 177, 50, '1945-08-14', '1945-08-20');
INSERT INTO public.military_service VALUES (223, 70, 50, '1945-08-05', '1945-08-27');
INSERT INTO public.military_service VALUES (224, 178, 1, '1941-05-31', '1941-06-24');
INSERT INTO public.military_service VALUES (225, 179, 1, '1941-04-07', '1941-07-30');
INSERT INTO public.military_service VALUES (226, 180, 2, '1941-03-08', '1941-08-14');
INSERT INTO public.military_service VALUES (227, 181, 2, '1941-04-02', '1941-09-01');
INSERT INTO public.military_service VALUES (228, 182, 4, '1941-04-17', '1941-07-25');
INSERT INTO public.military_service VALUES (229, 183, 4, '1941-06-06', '1941-08-03');
INSERT INTO public.military_service VALUES (230, 184, 4, '1941-04-10', '1941-08-06');
INSERT INTO public.military_service VALUES (231, 185, 5, '1941-06-13', '1941-08-26');
INSERT INTO public.military_service VALUES (232, 86, 22, '1943-10-01', '1943-11-01');
INSERT INTO public.military_service VALUES (233, 186, 27, '1943-02-16', '1943-05-18');
INSERT INTO public.military_service VALUES (234, 187, 31, '1942-09-19', '1943-01-02');
INSERT INTO public.military_service VALUES (235, 188, 31, '1942-09-18', '1942-11-20');
INSERT INTO public.military_service VALUES (236, 189, 32, '1945-03-26', '1945-04-30');
INSERT INTO public.military_service VALUES (237, 190, 33, '1943-08-17', '1943-12-08');
INSERT INTO public.military_service VALUES (238, 191, 36, '1944-11-07', '1945-05-07');
INSERT INTO public.military_service VALUES (239, 192, 36, '1943-06-04', '1943-12-22');
INSERT INTO public.military_service VALUES (240, 99, 36, '1943-11-03', '1944-07-30');
INSERT INTO public.military_service VALUES (241, 193, 36, '1943-08-23', '1944-05-05');
INSERT INTO public.military_service VALUES (242, 194, 41, '1944-03-29', '1945-07-31');
INSERT INTO public.military_service VALUES (243, 195, 41, '1943-10-05', '1944-04-29');
INSERT INTO public.military_service VALUES (244, 196, 42, '1944-09-12', '1945-03-15');
INSERT INTO public.military_service VALUES (245, 197, 42, '1944-09-12', '1944-10-18');
INSERT INTO public.military_service VALUES (246, 198, 42, '1944-10-18', '1944-11-16');
INSERT INTO public.military_service VALUES (247, 199, 49, '1944-06-09', '1945-02-15');
INSERT INTO public.military_service VALUES (248, 200, 49, '1944-05-18', '1945-03-17');
INSERT INTO public.military_service VALUES (249, 201, 7, '1941-11-27', '1942-04-26');
INSERT INTO public.military_service VALUES (250, 202, 25, '1942-02-10', '1942-10-03');
INSERT INTO public.military_service VALUES (251, 203, 29, '1942-07-22', '1943-04-17');
INSERT INTO public.military_service VALUES (252, 204, 30, '1942-10-22', '1943-11-26');
INSERT INTO public.military_service VALUES (253, 205, 30, '1943-11-26', '1944-05-27');
INSERT INTO public.military_service VALUES (254, 206, 33, '1942-05-20', '1942-12-11');
INSERT INTO public.military_service VALUES (255, 207, 42, '1944-09-28', '1945-03-13');
INSERT INTO public.military_service VALUES (256, 15, 30, '1943-10-17', '1944-07-26');
INSERT INTO public.military_service VALUES (257, 208, 15, '1941-03-17', '1941-09-02');
INSERT INTO public.military_service VALUES (258, 209, 15, '1941-05-15', '1941-06-27');
INSERT INTO public.military_service VALUES (259, 95, 24, '1941-12-24', '1942-01-16');
INSERT INTO public.military_service VALUES (260, 210, 24, '1942-04-20', '1942-06-10');
INSERT INTO public.military_service VALUES (261, 211, 30, '1943-04-03', '1943-11-11');


--
-- Data for Name: military_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.military_unit VALUES (1, '6-я стрелковая дивизия', 'пехота', '', '1918-05-03', NULL);
INSERT INTO public.military_unit VALUES (2, '42-я стрелковая дивизия', 'пехота', '', '1940-01-17', NULL);
INSERT INTO public.military_unit VALUES (3, '4-я армия (I формирования)', 'общевойсковая', '', '1939-01-01', NULL);
INSERT INTO public.military_unit VALUES (4, '16-я армия (I формирования)', 'общевойсковая', '', '1940-07-01', NULL);
INSERT INTO public.military_unit VALUES (5, '20-я армия (I формирования)', 'общевойсковая', '', '1941-04-02', NULL);
INSERT INTO public.military_unit VALUES (6, '50-я армия (I формирования)', 'общевойсковая', '', '1941-08-01', NULL);
INSERT INTO public.military_unit VALUES (7, '30-я армия (I формирования)', 'общевойсковая', '', '1941-07-13', NULL);
INSERT INTO public.military_unit VALUES (8, '413-я стрелковая дивизия', 'пехота', '', '1941-07-28', NULL);
INSERT INTO public.military_unit VALUES (9, '11-я армия (I формирования)', 'общевойсковая', '', '1939-01-01', NULL);
INSERT INTO public.military_unit VALUES (10, '34-я армия', 'общевойсковая', '', '1941-07-01', NULL);
INSERT INTO public.military_unit VALUES (11, '14-я армия (I формирования)', 'общевойсковая', '', '1939-11-01', NULL);
INSERT INTO public.military_unit VALUES (12, 'Карельский фронт', 'общевойсковая', '', '1941-08-23', NULL);
INSERT INTO public.military_unit VALUES (13, 'Ленинградский фронт', 'общевойсковая', '', '1941-08-23', NULL);
INSERT INTO public.military_unit VALUES (14, '8-я армия (I формирования)', 'общевойсковая', '', '1939-10-01', NULL);
INSERT INTO public.military_unit VALUES (15, '10-й стрелковый корпус (I формирования)', 'пехота', '', '1922-01-01', NULL);
INSERT INTO public.military_unit VALUES (16, 'Краснознамённый Балтийский флот', 'флот', '', '1703-05-18', NULL);
INSERT INTO public.military_unit VALUES (17, 'Северный флот', 'флот', '', '1937-05-11', NULL);
INSERT INTO public.military_unit VALUES (18, 'Приморская армия (I формирования)', 'общевойсковая', '', '1941-07-19', NULL);
INSERT INTO public.military_unit VALUES (19, 'Севастопольский оборонительный район', 'общевойсковая', '', '1941-11-04', NULL);
INSERT INTO public.military_unit VALUES (20, 'Черноморский флот', 'другое', '', '1783-05-13', NULL);
INSERT INTO public.military_unit VALUES (21, '18-я армия (I формирования)', 'общевойсковая', '', '1941-06-01', NULL);
INSERT INTO public.military_unit VALUES (22, '56-я армия', 'общевойсковая', '', '1941-10-01', NULL);
INSERT INTO public.military_unit VALUES (23, 'Отдельная Приморская армия', 'общевойсковая', '', '1943-11-01', NULL);
INSERT INTO public.military_unit VALUES (24, '6-я армия (II формирования)', 'общевойсковая', '', '1941-08-01', NULL);
INSERT INTO public.military_unit VALUES (25, '57-я армия (I формирования)', 'общевойсковая', '', '1941-10-01', NULL);
INSERT INTO public.military_unit VALUES (26, '40-я армия', 'общевойсковая', '', '1941-08-01', NULL);
INSERT INTO public.military_unit VALUES (27, '60-я армия (II формирования)', 'общевойсковая', '', '1942-07-09', NULL);
INSERT INTO public.military_unit VALUES (28, '62-я армия (I формирования)', 'общевойсковая', '', '1942-07-01', NULL);
INSERT INTO public.military_unit VALUES (29, '64-я армия', 'общевойсковая', '', '1942-07-01', NULL);
INSERT INTO public.military_unit VALUES (30, '65-я армия (II формирования)', 'общевойсковая', '', '1942-10-22', NULL);
INSERT INTO public.military_unit VALUES (31, '8-я воздушная армия', 'авиация', '', '1942-06-01', NULL);
INSERT INTO public.military_unit VALUES (32, '16-я воздушная армия', 'авиация', '', '1942-08-01', NULL);
INSERT INTO public.military_unit VALUES (33, '2-я воздушная армия', 'авиация', '', '1942-05-01', NULL);
INSERT INTO public.military_unit VALUES (34, '67-я армия', 'общевойсковая', '', '1942-10-10', NULL);
INSERT INTO public.military_unit VALUES (35, '2-я ударная армия', 'общевойсковая', '', '1941-12-25', NULL);
INSERT INTO public.military_unit VALUES (36, '5-я гвардейская армия', 'общевойсковая', '', '1943-04-16', NULL);
INSERT INTO public.military_unit VALUES (37, '6-я гвардейская армия', 'общевойсковая', '', '1943-04-16', NULL);
INSERT INTO public.military_unit VALUES (38, '4-я гвардейская армия', 'общевойсковая', '', '1943-04-16', NULL);
INSERT INTO public.military_unit VALUES (39, '8-я гвардейская армия', 'общевойсковая', '', '1943-05-05', NULL);
INSERT INTO public.military_unit VALUES (40, '11-я гвардейская армия', 'общевойсковая', '', '1943-04-16', NULL);
INSERT INTO public.military_unit VALUES (41, '3-я гвардейская танковая армия', 'танковые войска', '', '1943-05-14', NULL);
INSERT INTO public.military_unit VALUES (42, '6-я гвардейская танковая армия', 'танковые войска', '', '1944-09-12', NULL);
INSERT INTO public.military_unit VALUES (43, '1-й Белорусский фронт (II формирования)', 'общевойсковая', '', '1944-04-16', NULL);
INSERT INTO public.military_unit VALUES (44, '3-й Белорусский фронт (I формирования)', 'общевойсковая', '', '1944-04-24', NULL);
INSERT INTO public.military_unit VALUES (45, '2-й Белорусский фронт (II формирования)', 'общевойсковая', '', '1944-04-01', NULL);
INSERT INTO public.military_unit VALUES (46, '1-й Украинский фронт', 'общевойсковая', '', '1943-10-20', NULL);
INSERT INTO public.military_unit VALUES (47, '2-й Украинский фронт', 'общевойсковая', '', '1943-10-20', NULL);
INSERT INTO public.military_unit VALUES (48, '3-й Украинский фронт', 'общевойсковая', '', '1943-10-20', NULL);
INSERT INTO public.military_unit VALUES (49, '1-я воздушная армия', 'авиация', '', '1942-05-10', NULL);
INSERT INTO public.military_unit VALUES (50, '1-й Дальневосточный фронт', 'общевойсковая', '', '1945-08-05', NULL);
INSERT INTO public.military_unit VALUES (51, '2-й Дальневосточный фронт', 'общевойсковая', '', '1945-08-05', NULL);
INSERT INTO public.military_unit VALUES (52, '2-я гвардейская танковая армия', 'танковые войска', '', '1944-11-20', NULL);


--
-- Data for Name: schema_migrations; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.schema_migrations VALUES (1, '001_equipment_audit.sql', '2026-10-13 10:17:08.016423+03');


--
-- Data for Name: soldier; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.soldier VALUES (1, 'Осташенко Фёдор Афанасьевич', 1896, 'мужской', 'полковник', 'пехота', 'Красноярск', 'жив', '1918-09-03');
INSERT INTO public.soldier VALUES (2, 'Ковтуненко Фёдор Фёдорович', 1903, 'мужской', 'полковник', 'пехота', 'Новосибирск', 'жив', '1920-01-23');
INSERT INTO public.soldier VALUES (3, 'Фомин Ефим Моисеевич', 1909, 'мужской', 'полковой комиссар', 'пехота', 'Тула', 'убит', '1941-03-28');
INSERT INTO public.soldier VALUES (4, 'Гаврилов Пётр Михайлович', 1900, 'мужской', 'майор', 'пехота', 'Свердловск', 'ранен', '1939-11-20');
INSERT INTO public.soldier VALUES (5, 'Зубачёв Иван Николаевич', 1898, 'мужской', 'капитан', 'пехота', 'Иваново', 'ранен', '1940-11-25');
INSERT INTO public.soldier VALUES (9, 'Лукин Михаил Фёдорович', 1892, 'мужской', 'генерал-лейтенант', 'пехота', 'Саратов', 'жив', '1918-04-24');
INSERT INTO public.soldier VALUES (10, 'Семеновский Фёдор Алексеевич', 1901, 'мужской', 'дивизионный комиссар', 'пехота', 'Новосибирск', 'жив', '1919-08-02');
INSERT INTO public.soldier VALUES (11, 'Тарасов Николай Григорьевич', 1913, 'мужской', 'младший лейтенант', 'артиллерия', 'Минск', 'жив', '1941-08-07');
INSERT INTO public.soldier VALUES (12, 'Никитин Александр Михайлович', 1918, 'мужской', 'старший лейтенант медицинской службы', 'медицинская служба', 'Ярославль', 'ранен', '1937-07-08');
INSERT INTO public.soldier VALUES (13, 'Аверьянов Степан Васильевич', 1909, 'мужской', 'младший сержант', 'пехота', 'Горький', 'жив', '1941-02-08');
INSERT INTO public.soldier VALUES (14, 'Терешков Алексей Дмитриевич', 1893, 'мужской', 'генерал-майор', 'пехота', 'Ярославль', 'жив', '1918-10-21');
INSERT INTO public.soldier VALUES (15, 'Абилов Анатолий Абилович', 1915, 'мужской', 'гвардии подполковник', 'пехота', 'Ярославль', 'жив', '1935-04-04');
INSERT INTO public.soldier VALUES (16, 'Фаддеев Иван Иванович', 1898, 'мужской', 'генерал-майор', 'пехота', 'Тамбов', 'жив', '1918-03-04');
INSERT INTO public.soldier VALUES (17, 'Трибуц Владимир Филиппович', 1900, 'мужской', 'вице-адмирал', 'флот', 'Мурманск', 'жив', '1923-07-03');
INSERT INTO public.soldier VALUES (18, 'Кисляков Василий Павлович', 1916, 'мужской', 'старший сержант', 'морская пехота', 'Архангельск', 'жив', '1940-06-16');
INSERT INTO public.soldier VALUES (19, 'Сафонов Борис Феоктистович', 1915, 'мужской', 'краснофлотец', 'авиация', 'Москва', 'убит', '1933-08-01');
INSERT INTO public.soldier VALUES (20, 'Леонов Виктор Николаевич', 1916, 'мужской', 'старший краснофлотец', 'разведка', 'Свердловск', 'жив', '1942-11-04');
INSERT INTO public.soldier VALUES (21, 'Лунин Николай Александрович', 1907, 'мужской', 'старший краснофлотец', 'флот', 'Ленинград', 'жив', '1935-10-01');
INSERT INTO public.soldier VALUES (22, 'Фисанович Израиль Ильич', 1914, 'мужской', 'капитан-лейтенант', 'флот', 'Ленинград', 'жив', '1939-12-28');
INSERT INTO public.soldier VALUES (25, 'Ерёменко Андрей Иванович', 1892, 'мужской', 'генерал армии', 'пехота', 'Минск', 'жив', '1918-05-10');
INSERT INTO public.soldier VALUES (27, 'Романовский Владимир Захарович', 1896, 'мужской', 'генерал-лейтенант', 'пехота', 'Пенза', 'жив', '1918-06-29');
INSERT INTO public.soldier VALUES (29, 'Ибянский Николай Болеславович', 1893, 'мужской', 'генерал-майор', 'пехота', 'Челябинск', 'жив', '1918-11-26');
INSERT INTO public.soldier VALUES (30, 'Чуйков Василий Иванович', 1900, 'мужской', 'генерал-полковник', 'пехота', 'Челябинск', 'жив', '1923-12-23');
INSERT INTO public.soldier VALUES (32, 'Мерецков Кирилл Афанасьевич', 1897, 'мужской', 'Маршал Советского Союза', 'пехота', 'Тамбов', 'ранен', '1918-06-03');
INSERT INTO public.soldier VALUES (33, 'Пуркаев Максим Алексеевич', 1894, 'мужской', 'генерал армии', 'пехота', 'Владивосток', 'жив', '1918-05-19');
INSERT INTO public.soldier VALUES (34, 'Добрановский Николай Яковлевич', 1901, 'мужской', 'полковник', 'пехота', 'Благовещенск', 'жив', '1923-09-26');
INSERT INTO public.soldier VALUES (35, 'Богданов Семён Ильич', 1894, 'мужской', 'генерал-полковник танковых войск', 'танковые войска', 'Челябинск', 'жив', '1918-03-08');
INSERT INTO public.soldier VALUES (36, 'Кривошеин Семён Моисеевич', 1899, 'мужской', 'генерал-лейтенант танковых войск', 'танковые войска', 'Уфа', 'жив', '1918-09-22');
INSERT INTO public.soldier VALUES (37, 'Теляков Николай Матвеевич', 1901, 'мужской', 'генерал-майор танковых войск', 'танковые войска', 'Ярославль', 'жив', '1924-03-18');
INSERT INTO public.soldier VALUES (38, 'Вайнруб Евсей Григорьевич', 1909, 'мужской', 'подполковник', 'танковые войска', 'Курск', 'убит', '1932-10-17');
INSERT INTO public.soldier VALUES (39, 'Бабаян Амаяк Григорьевич', 1901, 'мужской', 'генерал-майор', 'пехота', 'Тамбов', 'жив', '1919-10-22');
INSERT INTO public.soldier VALUES (40, 'Болдин Иван Васильевич', 1892, 'мужской', 'генерал-лейтенант', 'пехота', 'Вологда', 'ранен', '1918-04-11');
INSERT INTO public.soldier VALUES (41, 'Ермаков Аркадий Николаевич', 1899, 'мужской', 'генерал-майор', 'пехота', 'Киров', 'жив', '1921-02-12');
INSERT INTO public.soldier VALUES (42, 'Петров Михаил Петрович', 1898, 'мужской', 'генерал-майор', 'пехота', 'Харьков', 'ранен', '1918-12-27');
INSERT INTO public.soldier VALUES (43, 'Лелюшенко Дмитрий Данилович', 1901, 'мужской', 'полковник', 'пехота', 'Киев', 'ранен', '1920-07-29');
INSERT INTO public.soldier VALUES (45, 'Колпакчи Владимир Яковлевич', 1899, 'мужской', 'генерал-лейтенант', 'пехота', 'Калинин', 'жив', '1921-02-12');
INSERT INTO public.soldier VALUES (46, 'Морозов Василий Иванович', 1897, 'мужской', 'генерал-майор', 'пехота', 'Челябинск', 'жив', '1921-02-07');
INSERT INTO public.soldier VALUES (47, 'Курочкин Павел Алексеевич', 1900, 'мужской', 'генерал-лейтенант', 'пехота', 'Иваново', 'жив', '1923-01-31');
INSERT INTO public.soldier VALUES (48, 'Лопатин Антон Иванович', 1897, 'мужской', 'генерал-майор', 'пехота', 'Саратов', 'жив', '1918-08-21');
INSERT INTO public.soldier VALUES (49, 'Федюнинский Иван Иванович', 1900, 'мужской', 'полковник', 'пехота', 'Новосибирск', 'ранен', '1919-08-04');
INSERT INTO public.soldier VALUES (50, 'Баграмян Иван Христофорович', 1897, 'мужской', 'генерал армии', 'пехота', 'Тула', 'жив', '1921-10-18');
INSERT INTO public.soldier VALUES (51, 'Качанов Кузьма Максимович', 1901, 'мужской', 'генерал-майор', 'пехота', 'Минск', 'жив', '1925-05-28');
INSERT INTO public.soldier VALUES (52, 'Кочанов Николай Ильич', 1898, 'мужской', 'генерал-майор', 'пехота', 'Свердловск', 'жив', '1922-04-22');
INSERT INTO public.soldier VALUES (53, 'Берзарин Николай Эрастович', 1904, 'мужской', 'полковник', 'пехота', 'Казань', 'жив', '1923-07-20');
INSERT INTO public.soldier VALUES (54, 'Ксенофонтов Александр Сергеевич', 1894, 'мужской', 'полковник', 'пехота', 'Ярославль', 'жив', '1918-11-29');
INSERT INTO public.soldier VALUES (55, 'Фролов Валериан Александрович', 1895, 'мужской', 'генерал армии', 'пехота', 'Горький', 'жив', '1918-08-06');
INSERT INTO public.soldier VALUES (56, 'Панин Роман Иванович', 1897, 'мужской', 'полковник', 'пехота', 'Киров', 'жив', '1918-04-07');
INSERT INTO public.soldier VALUES (57, 'Щербаков Владимир Иванович', 1901, 'мужской', 'генерал-лейтенант', 'пехота', 'Минск', 'жив', '1922-02-04');
INSERT INTO public.soldier VALUES (58, 'Попов Маркиан Михайлович', 1902, 'мужской', 'генерал-майор', 'пехота', 'Иваново', 'жив', '1922-12-08');
INSERT INTO public.soldier VALUES (59, 'Ворошилов Климент Ефремович', 1881, 'мужской', 'Маршал Советского Союза', 'пехота', 'Новосибирск', 'ранен', '1918-06-14');
INSERT INTO public.soldier VALUES (60, 'Жуков Георгий Константинович', 1896, 'мужской', 'генерал армии', 'пехота', 'Иваново', 'жив', '1918-10-11');
INSERT INTO public.soldier VALUES (61, 'Хозин Михаил Семёнович', 1896, 'мужской', 'генерал армии', 'пехота', 'Ярославль', 'жив', '1918-02-24');
INSERT INTO public.soldier VALUES (62, 'Говоров Леонид Александрович', 1897, 'мужской', 'генерал армии', 'пехота', 'Воронеж', 'жив', '1918-04-30');
INSERT INTO public.soldier VALUES (64, 'Стариков Филипп Никанорович', 1896, 'мужской', 'генерал-майор', 'пехота', 'Киров', 'жив', '1918-08-02');
INSERT INTO public.soldier VALUES (65, 'Николаев Иван Фёдорович', 1900, 'мужской', 'генерал-майор', 'пехота', 'Горький', 'жив', '1920-01-10');
INSERT INTO public.soldier VALUES (66, 'Преображенский Евгений Николаевич', 1909, 'мужской', 'полковник', 'авиация', 'Воронеж', 'жив', '1928-10-18');
INSERT INTO public.soldier VALUES (67, 'Челноков Николай Васильевич', 1906, 'мужской', 'старшина 2-й статьи', 'авиация', 'Москва', 'жив', '1940-11-30');
INSERT INTO public.soldier VALUES (68, 'Борзов Иван Иванович', 1915, 'мужской', 'краснофлотец', 'авиация', 'Воронеж', 'жив', '1941-05-15');
INSERT INTO public.soldier VALUES (69, 'Самохин Михаил Иванович', 1902, 'мужской', 'генерал-лейтенант', 'авиация', 'Сталинград', 'жив', '1925-07-09');
INSERT INTO public.soldier VALUES (70, 'Крылов Николай Иванович', 1903, 'мужской', 'генерал-полковник', 'пехота', 'Тула', 'ранен', '1923-03-24');
INSERT INTO public.soldier VALUES (72, 'Рыжих Николай Кирьянович', 1913, 'мужской', 'сержант', 'артиллерия', 'Смоленск', 'убит', '1941-05-19');
INSERT INTO public.soldier VALUES (75, 'Слесарев Иван Никитович', 1920, 'мужской', 'красноармеец', 'морская пехота', 'Одесса', 'убит', '1941-09-05');
INSERT INTO public.soldier VALUES (76, 'Шаринов Борис Львович', 1910, 'мужской', 'старший сержант', 'морская пехота', 'Ростов-на-Дону', 'убит', '1941-07-02');
INSERT INTO public.soldier VALUES (78, 'Горпищенко Павел Николаевич', 1893, 'мужской', 'старший краснофлотец', 'морская пехота', 'Керчь', 'жив', '1940-05-16');
INSERT INTO public.soldier VALUES (79, 'Ефименко Леонтий Николаевич', 1917, 'мужской', 'старшина 2-й статьи', 'морская пехота', 'Севастополь', 'убит', '1941-09-18');
INSERT INTO public.soldier VALUES (81, 'Смирнов Андрей Кириллович', 1895, 'мужской', 'генерал-лейтенант', 'пехота', 'Ярославль', 'жив', '1918-10-24');
INSERT INTO public.soldier VALUES (82, 'Ремезов Фёдор Никитич', 1896, 'мужской', 'генерал-лейтенант', 'пехота', 'Казань', 'жив', '1920-01-25');
INSERT INTO public.soldier VALUES (83, 'Цыганов Виктор Викторович', 1908, 'мужской', 'генерал-майор', 'пехота', 'Вологда', 'ранен', '1927-06-27');
INSERT INTO public.soldier VALUES (84, 'Рыжов Александр Иванович', 1895, 'мужской', 'генерал-майор', 'пехота', 'Харьков', 'жив', '1918-10-18');
INSERT INTO public.soldier VALUES (85, 'Гречко Андрей Антонович', 1903, 'мужской', 'генерал-майор', 'пехота', 'Свердловск', 'ранен', '1925-05-04');
INSERT INTO public.soldier VALUES (86, 'Мельник Кондрат Семёнович', 1900, 'мужской', 'генерал-лейтенант', 'пехота', 'Красноярск', 'жив', '1918-08-20');
INSERT INTO public.soldier VALUES (87, 'Шишенин Гавриил Данилович', 1897, 'мужской', 'полковник', 'пехота', 'Иваново', 'жив', '1918-02-05');
INSERT INTO public.soldier VALUES (88, 'Епанечников Семён Семёнович', 1903, 'мужской', 'полковник', 'пехота', 'Казань', 'жив', '1922-04-15');
INSERT INTO public.soldier VALUES (89, 'Малиновский Родион Яковлевич', 1898, 'мужской', 'генерал армии', 'пехота', 'Ростов-на-Дону', 'жив', '1920-04-15');
INSERT INTO public.soldier VALUES (90, 'Городнянский Авксентий Михайлович', 1896, 'мужской', 'генерал-лейтенант', 'пехота', 'Новосибирск', 'жив', '1918-11-11');
INSERT INTO public.soldier VALUES (91, 'Рябышев Дмитрий Иванович', 1894, 'мужской', 'генерал-майор', 'пехота', 'Горький', 'ранен', '1918-01-25');
INSERT INTO public.soldier VALUES (92, 'Подлас Кузьма Петрович', 1893, 'мужской', 'генерал-лейтенант', 'пехота', 'Тула', 'жив', '1918-05-22');
INSERT INTO public.soldier VALUES (93, 'Толбухин Фёдор Иванович', 1894, 'мужской', 'генерал армии', 'пехота', 'Казань', 'жив', '1918-08-31');
INSERT INTO public.soldier VALUES (95, 'Москаленко Кирилл Семёнович', 1902, 'мужской', 'генерал-майор артиллерии', 'артиллерия', 'Казань', 'жив', '1925-10-31');
INSERT INTO public.soldier VALUES (96, 'Жмаченко Филипп Феодосьевич', 1895, 'мужской', 'генерал-лейтенант', 'пехота', 'Киев', 'ранен', '1918-04-02');
INSERT INTO public.soldier VALUES (98, 'Черняховский Иван Данилович', 1906, 'мужской', 'генерал армии', 'пехота', 'Вологда', 'жив', '1928-08-28');
INSERT INTO public.soldier VALUES (99, 'Родимцев Александр Ильич', 1905, 'мужской', 'генерал-майор', 'пехота', 'Саратов', 'ранен', '1924-03-02');
INSERT INTO public.soldier VALUES (102, 'Батов Павел Иванович', 1897, 'мужской', 'генерал-лейтенант', 'пехота', 'Горький', 'жив', '1918-03-02');
INSERT INTO public.soldier VALUES (103, 'Хрюкин Тимофей Тимофеевич', 1910, 'мужской', 'полковник', 'авиация', 'Казань', 'ранен', '1929-05-15');
INSERT INTO public.soldier VALUES (104, 'Ерёмин Борис Николаевич', 1913, 'мужской', 'старший сержант', 'авиация', 'Сталинград', 'жив', '1942-10-06');
INSERT INTO public.soldier VALUES (106, 'Степанов Павел Степанович', 1901, 'мужской', 'полковник', 'авиация', 'Воронеж', 'жив', '1919-07-01');
INSERT INTO public.soldier VALUES (107, 'Утин Александр Васильевич', 1906, 'мужской', 'генерал-майор', 'авиация', 'Сталинград', 'жив', '1942-02-20');
INSERT INTO public.soldier VALUES (108, 'Полбин Иван Семёнович', 1905, 'мужской', 'подполковник', 'авиация', 'Казань', 'жив', '1942-03-20');
INSERT INTO public.soldier VALUES (109, 'Устинов Степан Яковлевич', 1900, 'мужской', 'полковник', 'авиация', 'Москва', 'жив', '1920-02-29');
INSERT INTO public.soldier VALUES (110, 'Смирнов Кондрат Никифорович', 1900, 'мужской', 'генерал-майор', 'авиация', 'Москва', 'жив', '1918-08-29');
INSERT INTO public.soldier VALUES (111, 'Красовский Степан Акимович', 1897, 'мужской', 'генерал-лейтенант', 'авиация', 'Казань', 'жив', '1918-06-30');
INSERT INTO public.soldier VALUES (112, 'Свиридов Владимир Петрович', 1897, 'мужской', 'полковник', 'пехота', 'Киев', 'ранен', '1918-05-26');
INSERT INTO public.soldier VALUES (113, 'Клыков Николай Кузьмич', 1888, 'мужской', 'полковник', 'пехота', 'Киров', 'жив', '1918-04-21');
INSERT INTO public.soldier VALUES (114, 'Власов Андрей Андреевич', 1901, 'мужской', 'генерал-майор', 'пехота', 'Свердловск', 'ранен', '1918-04-07');
INSERT INTO public.soldier VALUES (115, 'Соколов Григорий Григорьевич', 1904, 'мужской', 'полковник', 'пехота', 'Киев', 'жив', '1926-12-06');
INSERT INTO public.soldier VALUES (117, 'Кулик Григорий Иванович', 1890, 'мужской', 'генерал-лейтенант', 'пехота', 'Воронеж', 'жив', '1918-06-09');
INSERT INTO public.soldier VALUES (118, 'Зыгин Алексей Иванович', 1896, 'мужской', 'генерал-майор', 'пехота', 'Смоленск', 'жив', '1918-07-09');
INSERT INTO public.soldier VALUES (119, 'Галанин Иван Васильевич', 1899, 'мужской', 'полковник', 'пехота', 'Омск', 'жив', '1923-02-04');
INSERT INTO public.soldier VALUES (120, 'Захаров Георгий Фёдорович', 1897, 'мужской', 'генерал-лейтенант', 'пехота', 'Красноярск', 'жив', '1918-06-17');
INSERT INTO public.soldier VALUES (122, 'Шеменков Афанасий Дмитриевич', 1896, 'мужской', 'генерал-лейтенант', 'пехота', 'Тула', 'жив', '1918-01-18');
INSERT INTO public.soldier VALUES (124, 'Шафранов Пётр Григорьевич', 1901, 'мужской', 'генерал-майор', 'пехота', 'Саратов', 'жив', '1943-03-25');
INSERT INTO public.soldier VALUES (127, 'Митрофанов Василий Андреевич', 1895, 'мужской', 'гвардии генерал-майор танковых войск', 'танковые войска', 'Челябинск', 'жив', '1918-05-22');
INSERT INTO public.soldier VALUES (128, 'Кравченко Андрей Григорьевич', 1899, 'мужской', 'генерал-полковник танковых войск', 'танковые войска', 'Владивосток', 'жив', '1921-04-14');
INSERT INTO public.soldier VALUES (129, 'Рокоссовский Константин Константинович', 1896, 'мужской', 'Маршал Советского Союза', 'пехота', 'Челябинск', 'жив', '1918-05-20');
INSERT INTO public.soldier VALUES (132, 'Казаков Василий Иванович', 1898, 'мужской', 'полковник', 'артиллерия', 'Саратов', 'жив', '1920-03-14');
INSERT INTO public.soldier VALUES (133, 'Василевский Александр Михайлович', 1895, 'мужской', 'Маршал Советского Союза', 'пехота', 'Ростов-на-Дону', 'жив', '1918-11-27');
INSERT INTO public.soldier VALUES (134, 'Покровский Александр Петрович', 1898, 'мужской', 'генерал-майор', 'пехота', 'Вологда', 'жив', '1918-11-02');
INSERT INTO public.soldier VALUES (135, 'Макаров Василий Емельянович', 1903, 'мужской', 'полковник', 'пехота', 'Смоленск', 'жив', '1921-12-07');
INSERT INTO public.soldier VALUES (136, 'Боголюбов Александр Николаевич', 1900, 'мужской', 'генерал-майор', 'пехота', 'Куйбышев', 'жив', '1922-02-22');
INSERT INTO public.soldier VALUES (137, 'Субботин Николай Михайлович', 1902, 'мужской', 'генерал-лейтенант', 'пехота', 'Киров', 'жив', '1921-09-29');
INSERT INTO public.soldier VALUES (139, 'Конев Иван Степанович', 1897, 'мужской', 'Маршал Советского Союза', 'пехота', 'Смоленск', 'жив', '1920-07-08');
INSERT INTO public.soldier VALUES (140, 'Соколовский Василий Данилович', 1897, 'мужской', 'генерал-лейтенант', 'пехота', 'Ростов-на-Дону', 'жив', '1918-10-28');
INSERT INTO public.soldier VALUES (141, 'Крайнюков Константин Васильевич', 1902, 'мужской', 'полковник', 'пехота', 'Курск', 'ранен', '1926-02-05');
INSERT INTO public.soldier VALUES (142, 'Захаров Матвей Васильевич', 1898, 'мужской', 'генерал-лейтенант', 'пехота', 'Пенза', 'жив', '1922-06-28');
INSERT INTO public.soldier VALUES (143, 'Сусайков Иван Захарович', 1903, 'мужской', 'генерал-лейтенант', 'пехота', 'Казань', 'жив', '1925-12-06');
INSERT INTO public.soldier VALUES (144, 'Фомин Дмитрий Иванович', 1905, 'мужской', 'полковник', 'артиллерия', 'Воронеж', 'жив', '1926-11-24');
INSERT INTO public.soldier VALUES (145, 'Бирюзов Сергей Семёнович', 1904, 'мужской', 'генерал-майор', 'пехота', 'Рязань', 'жив', '1924-06-23');
INSERT INTO public.soldier VALUES (146, 'Иванов Семён Павлович', 1907, 'мужской', 'полковник', 'пехота', 'Тула', 'жив', '1927-11-27');
INSERT INTO public.soldier VALUES (147, 'Желтов Алексей Сергеевич', 1904, 'мужской', 'генерал-лейтенант', 'пехота', 'Тула', 'жив', '1924-07-20');
INSERT INTO public.soldier VALUES (148, 'Громов Михаил Михайлович', 1899, 'мужской', 'полковник', 'авиация', 'Энгельс', 'жив', '1920-05-24');
INSERT INTO public.soldier VALUES (149, 'Науменко Сергей Васильевич', 1901, 'мужской', 'генерал-майор', 'авиация', 'Москва', 'жив', '1923-03-11');
INSERT INTO public.soldier VALUES (150, 'Крутиков Алексей Николаевич', 1895, 'мужской', 'генерал-лейтенант', 'пехота', 'Красноярск', 'жив', '1918-09-16');
INSERT INTO public.soldier VALUES (151, 'Штыков Терентий Фомич', 1907, 'мужской', 'генерал-полковник', 'пехота', 'Благовещенск', 'ранен', '1927-12-27');
INSERT INTO public.soldier VALUES (152, 'Леонов Дмитрий Сергеевич', 1899, 'мужской', 'полковник', 'пехота', 'Владивосток', 'жив', '1918-07-17');
INSERT INTO public.soldier VALUES (153, 'Шевченко Фёдор Иванович', 1896, 'мужской', 'полковник', 'пехота', 'Иркутск', 'жив', '1919-01-09');
INSERT INTO public.soldier VALUES (154, 'Жигарев Павел Фёдорович', 1900, 'мужской', 'генерал-майор', 'авиация', 'Чита', 'жив', '1922-04-14');
INSERT INTO public.soldier VALUES (155, 'Лазаренко Иван Сидорович', 1895, 'мужской', 'генерал-майор', 'пехота', 'Тула', 'жив', '1939-08-20');
INSERT INTO public.soldier VALUES (156, 'Ершаков Филипп Афанасьевич', 1893, 'мужской', 'генерал-лейтенант', 'пехота', 'Свердловск', 'жив', '1918-06-19');
INSERT INTO public.soldier VALUES (157, 'Свиридов Карп Васильевич', 1896, 'мужской', 'подполковник', 'пехота', 'Киров', 'жив', '1941-08-05');
INSERT INTO public.soldier VALUES (158, 'Вещезерский Георгий Александрович', 1897, 'мужской', 'подполковник', 'пехота', 'Иваново', 'жив', '1941-06-25');
INSERT INTO public.soldier VALUES (159, 'Никишин Николай Николаевич', 1896, 'мужской', 'подполковник', 'пехота', 'Куйбышев', 'ранен', '1943-10-18');
INSERT INTO public.soldier VALUES (160, 'Сквирский Лев Соломонович', 1903, 'мужской', 'генерал-лейтенант', 'пехота', 'Красноярск', 'жив', '1921-05-04');
INSERT INTO public.soldier VALUES (161, 'Пигаревич Борис Алексеевич', 1898, 'мужской', 'полковник', 'пехота', 'Курск', 'жив', '1919-02-02');
INSERT INTO public.soldier VALUES (162, 'Любовцев Илья Михайлович', 1903, 'мужской', 'генерал-майор', 'пехота', 'Тамбов', 'жив', '1927-05-17');
INSERT INTO public.soldier VALUES (163, 'Камков Фёдор Васильевич', 1898, 'мужской', 'генерал-майор', 'пехота', 'Рязань', 'ранен', '1918-06-20');
INSERT INTO public.soldier VALUES (164, 'Леселидзе Константин Николаевич', 1903, 'мужской', 'генерал-майор', 'пехота', 'Тула', 'жив', '1923-03-16');
INSERT INTO public.soldier VALUES (165, 'Батюня Александр Григорьевич', 1898, 'мужской', 'генерал-майор', 'пехота', 'Рязань', 'жив', '1918-07-22');
INSERT INTO public.soldier VALUES (166, 'Анисов Анатолий Фёдорович', 1899, 'мужской', 'генерал-майор', 'пехота', 'Красноярск', 'жив', '1918-01-22');
INSERT INTO public.soldier VALUES (167, 'Крылов Сергей Николаевич', 1909, 'мужской', 'старший сержант', 'пехота', 'Воронеж', 'убит', '1942-05-06');
INSERT INTO public.soldier VALUES (168, 'Сафиулин Ганий Бекинович', 1905, 'мужской', 'полковник', 'пехота', 'Киев', 'ранен', '1941-05-28');
INSERT INTO public.soldier VALUES (169, 'Мышастый Георгий Никифорович', 1906, 'мужской', 'гвардии подполковник', 'авиация', 'Сталинград', 'жив', '1924-05-04');
INSERT INTO public.soldier VALUES (171, 'Черепанов Александр Иванович', 1895, 'мужской', 'генерал-лейтенант', 'пехота', 'Смоленск', 'жив', '1918-05-02');
INSERT INTO public.soldier VALUES (172, 'Пеньковский Валентин Антонович', 1904, 'мужской', 'полковник', 'пехота', 'Уфа', 'жив', '1923-08-06');
INSERT INTO public.soldier VALUES (173, 'Крайнов Павел Иванович', 1910, 'мужской', 'генерал-майор', 'пехота', 'Вологда', 'жив', '1928-03-16');
INSERT INTO public.soldier VALUES (174, 'Абрамов Константин Кирикович', 1906, 'мужской', 'полковник', 'пехота', 'Ярославль', 'жив', '1927-05-02');
INSERT INTO public.soldier VALUES (175, 'Вайнруб Матвей Григорьевич', 1906, 'мужской', 'генерал-лейтенант', 'танковые войска', 'Смоленск', 'жив', '1927-01-27');
INSERT INTO public.soldier VALUES (176, 'Захаров Георгий Нефёдович', 1908, 'мужской', 'подполковник', 'авиация', 'Воронеж', 'жив', '1943-12-23');
INSERT INTO public.soldier VALUES (177, 'Белобородов Афанасий Павлантьевич', 1903, 'мужской', 'генерал-полковник', 'пехота', 'Хабаровск', 'жив', '1923-06-24');
INSERT INTO public.soldier VALUES (178, 'Буров Константин Михайлович', 1916, 'мужской', 'младший сержант', 'пехота', 'Алма-Ата', 'пропал без вести', '1940-02-08');
INSERT INTO public.soldier VALUES (179, 'Егоров Пётр Егорович', 1915, 'мужской', 'младший сержант', 'пехота', 'Минск', 'пропал без вести', '1940-01-01');
INSERT INTO public.soldier VALUES (180, 'Варфоломеев Алексей Климович', 1921, 'мужской', 'красноармеец', 'пехота', 'Рязань', 'ранен', '1940-09-15');
INSERT INTO public.soldier VALUES (181, 'Васеха Николай Иосифович', 1921, 'мужской', 'красноармеец', 'пехота', 'Тула', 'убит', '1940-10-13');
INSERT INTO public.soldier VALUES (182, 'Чернышёв Пётр Николаевич', 1894, 'мужской', 'полковник', 'пехота', 'Киев', 'пропал без вести', '1918-05-15');
INSERT INTO public.soldier VALUES (183, 'Артеменко Трофим Лукьянович', 1903, 'мужской', 'генерал-майор артиллерии', 'артиллерия', 'Омск', 'ранен', '1927-01-31');
INSERT INTO public.soldier VALUES (184, 'Лобачёв Алексей Андреевич', 1903, 'мужской', 'генерал-лейтенант', 'пехота', 'Киров', 'жив', '1922-12-17');
INSERT INTO public.soldier VALUES (185, 'Алексеенко Илья Прокофьевич', 1899, 'мужской', 'генерал-майор танковых войск', 'танковые войска', 'Куйбышев', 'жив', '1918-03-15');
INSERT INTO public.soldier VALUES (186, 'Тер-Гаспарян Геворк Андреевич', 1907, 'мужской', 'полковник', 'пехота', 'Омск', 'жив', '1930-09-29');
INSERT INTO public.soldier VALUES (187, 'Литвяк Лидия Владимировна', 1921, 'женский', 'гвардии старший лейтенант', 'авиация', 'Саратов', 'пропал без вести', '1942-08-22');
INSERT INTO public.soldier VALUES (188, 'Буданова Екатерина Васильевна', 1916, 'женский', 'лейтенант', 'авиация', 'Горький', 'убит', '1941-04-20');
INSERT INTO public.soldier VALUES (189, 'Кожедуб Иван Никитович', 1920, 'мужской', 'гвардии майор', 'авиация', 'Сталинград', 'жив', '1940-01-01');
INSERT INTO public.soldier VALUES (190, 'Покрышкин Александр Иванович', 1913, 'мужской', 'полковник', 'авиация', 'Энгельс', 'жив', '1932-06-17');
INSERT INTO public.soldier VALUES (191, 'Кривулин Абрам Моисеевич', 1898, 'мужской', 'генерал-майор', 'пехота', 'Минск', 'жив', '1920-11-17');
INSERT INTO public.soldier VALUES (192, 'Лямин Николай Иванович', 1909, 'мужской', 'генерал-майор', 'пехота', 'Рязань', 'жив', '1928-06-12');
INSERT INTO public.soldier VALUES (193, 'Бакланов Глеб Владимирович', 1910, 'мужской', 'подполковник', 'пехота', 'Калинин', 'пропал без вести', '1943-05-03');
INSERT INTO public.soldier VALUES (194, 'Бахметьев Дмитрий Дмитриевич', 1908, 'мужской', 'гвардии генерал-майор танковых войск', 'танковые войска', 'Киров', 'жив', '1927-09-13');
INSERT INTO public.soldier VALUES (195, 'Сухов Иван Прокофьевич', 1894, 'мужской', 'гвардии генерал-майор танковых войск', 'танковые войска', 'Иваново', 'жив', '1918-02-15');
INSERT INTO public.soldier VALUES (196, 'Туманян Гай Лазаревич', 1899, 'мужской', 'генерал-майор танковых войск', 'танковые войска', 'Иркутск', 'жив', '1918-03-21');
INSERT INTO public.soldier VALUES (197, 'Заев Дмитрий Иванович', 1907, 'мужской', 'генерал-майор танковых войск', 'танковые войска', 'Хабаровск', 'жив', '1924-09-01');
INSERT INTO public.soldier VALUES (198, 'Штромберг Альберт Иванович', 1906, 'мужской', 'генерал-лейтенант танковых войск', 'танковые войска', 'Хабаровск', 'ранен', '1929-09-09');
INSERT INTO public.soldier VALUES (199, 'Пуйяд Пьер', 1901, 'мужской', 'полковник', 'авиация', 'Сталинград', 'пропал без вести', '1920-05-06');
INSERT INTO public.soldier VALUES (200, 'Дельфино Луи', 1916, 'мужской', 'майор', 'авиация', 'Москва', 'жив', '1943-08-31');
INSERT INTO public.soldier VALUES (201, 'Хетагуров Георгий Иванович', 1903, 'мужской', 'генерал-майор артиллерии', 'артиллерия', 'Калинин', 'жив', '1923-08-29');
INSERT INTO public.soldier VALUES (202, 'Русских Иван Григорьевич', 1907, 'мужской', 'полковник', 'морская пехота', 'Ленинград', 'ранен', '1930-02-17');
INSERT INTO public.soldier VALUES (203, 'Сердюк Зиновий Тимофеевич', 1896, 'мужской', 'бригадный комиссар', 'пехота', 'Вологда', 'жив', '1918-11-14');
INSERT INTO public.soldier VALUES (204, 'Глебов Иван Семёнович', 1892, 'мужской', 'полковник', 'пехота', 'Киев', 'жив', '1918-07-15');
INSERT INTO public.soldier VALUES (205, 'Бобков Михаил Владимирович', 1902, 'мужской', 'генерал-майор', 'пехота', 'Уфа', 'жив', '1922-11-18');
INSERT INTO public.soldier VALUES (206, 'Тельнов Константин Иванович', 1893, 'мужской', 'полковник', 'авиация', 'Горький', 'жив', '1918-01-28');
INSERT INTO public.soldier VALUES (207, 'Катков Фёдор Григорьевич', 1911, 'мужской', 'генерал-лейтенант танковых войск', 'танковые войска', 'Хабаровск', 'жив', '1932-03-04');
INSERT INTO public.soldier VALUES (208, 'Богданов Павел Васильевич', 1900, 'мужской', 'генерал-майор', 'пехота', 'Свердловск', 'жив', '1924-01-05');
INSERT INTO public.soldier VALUES (209, 'Голубев Михаил Иванович', 1907, 'мужской', 'полковник', 'пехота', 'Саратов', 'пропал без вести', '1929-03-17');
INSERT INTO public.soldier VALUES (210, 'Данилов Леонид Лаврентьевич', 1901, 'мужской', 'бригадный комиссар', 'пехота', 'Свердловск', 'жив', '1924-10-29');
INSERT INTO public.soldier VALUES (211, 'Радецкий Николай Антонович', 1903, 'мужской', 'генерал-майор', 'пехота', 'Казань', 'ранен', '1925-08-14');
INSERT INTO public.soldier VALUES (212, 'Павлов Яков Федотович', 1917, 'мужской', 'гвардии сержант', 'пехота', 'Уфа', 'убит', '1942-08-19');
INSERT INTO public.soldier VALUES (213, 'Ермаков Иван Дмитриевич', 1923, 'мужской', 'красноармеец', 'пехота', 'Горький', 'ранен', '1942-04-13');
INSERT INTO public.soldier VALUES (214, 'Шульга Фёдор Иванович', 1915, 'мужской', 'красноармеец', 'пехота', 'Ростов-на-Дону', 'жив', '1942-09-09');
INSERT INTO public.soldier VALUES (215, 'Яковлев Кирилл Иванович', 1910, 'мужской', 'старшина медицинской службы', 'медицинская служба', 'Калинин', 'жив', '1942-11-27');
INSERT INTO public.soldier VALUES (216, 'Ригачин Николай Иванович', 1911, 'мужской', 'гвардии рядовой', 'разведка', 'Омск', 'жив', '1944-11-21');
INSERT INTO public.soldier VALUES (217, 'Аминов Зариф Хурамшович', 1915, 'мужской', 'гвардии сержант', 'артиллерия', 'Омск', 'жив', '1943-02-15');
INSERT INTO public.soldier VALUES (218, 'Колтыга Фёдор Андреевич', 1919, 'мужской', 'старший сержант', 'артиллерия', 'Киров', 'пропал без вести', '1942-09-23');
INSERT INTO public.soldier VALUES (219, 'Кравченко Леонтий Гаврилович', 1925, 'мужской', 'красноармеец', 'пехота', 'Благовещенск', 'убит', '1944-08-06');
INSERT INTO public.soldier VALUES (220, 'Голубец Иван Карпович', 1916, 'мужской', 'старший краснофлотец', 'флот', 'Николаев', 'жив', '1940-09-04');
INSERT INTO public.soldier VALUES (221, 'Евтеев Иван Алексеевич', 1918, 'мужской', 'краснофлотец', 'морская пехота', 'Севастополь', 'убит', '1942-02-02');
INSERT INTO public.soldier VALUES (222, 'Ичмслян Гарегин Сетракович', 1922, 'мужской', 'краснофлотец', 'флот', 'Ростов-на-Дону', 'убит', '1942-01-18');
INSERT INTO public.soldier VALUES (223, 'Рудомётов Михаил Фёдорович', 1914, 'мужской', 'красноармеец', 'пехота', 'Ярославль', 'убит', '1941-11-30');
INSERT INTO public.soldier VALUES (224, 'Вяльцев Фёдор Иванович', 1911, 'мужской', 'ефрейтор', 'артиллерия', 'Челябинск', 'жив', '1942-08-01');
INSERT INTO public.soldier VALUES (225, 'Киктенко Пётр Иванович', 1914, 'мужской', 'младший сержант', 'артиллерия', 'Горький', 'убит', '1942-03-25');
INSERT INTO public.soldier VALUES (226, 'Лукашевич Андрей Сергеевич', 1921, 'мужской', 'красноармеец', 'артиллерия', 'Челябинск', 'убит', '1941-09-07');
INSERT INTO public.soldier VALUES (227, 'Злидер Владимир Алексеевич', 1922, 'мужской', 'сержант', 'артиллерия', 'Новосибирск', 'жив', '1941-05-30');
INSERT INTO public.soldier VALUES (228, 'Чёрный Иван Александрович', 1919, 'мужской', 'красноармеец', 'связисты', 'Омск', 'пропал без вести', '1941-07-04');
INSERT INTO public.soldier VALUES (229, 'Краснощёкова Валентина Николаевна', 1922, 'женский', 'младший сержант', 'авиация', 'Саратов', 'ранен', '1941-10-10');
INSERT INTO public.soldier VALUES (230, 'Конобаев Василий Сергеевич', 1921, 'мужской', 'сержант', 'авиация', 'Днепропетровск', 'убит', '1940-06-20');
INSERT INTO public.soldier VALUES (231, 'Копнов Александр Петрович', 1918, 'мужской', 'гвардии старший сержант', 'артиллерия', 'Куйбышев', 'жив', '1941-07-01');
INSERT INTO public.soldier VALUES (232, 'Шерстов Николай Николаевич', 1925, 'мужской', 'старший сержант', 'артиллерия', 'Свердловск', 'ранен', '1944-08-24');
INSERT INTO public.soldier VALUES (233, 'Комарычев Георгий Поликарпович', 1916, 'мужской', 'гвардии старший сержант', 'танковые войска', 'Киев', 'убит', '1943-08-25');
INSERT INTO public.soldier VALUES (234, 'Барахтаев Егор Васильевич', 1921, 'мужской', 'красноармеец', 'пехота', 'Тамбов', 'убит', '1941-04-02');
INSERT INTO public.soldier VALUES (235, 'Юнушкин Николай Петрович', 1924, 'мужской', 'гвардии ефрейтор', 'артиллерия', 'Ярославль', 'жив', '1942-08-01');
INSERT INTO public.soldier VALUES (236, 'Крюков Дмитрий Иванович', 1908, 'мужской', 'красноармеец', 'инженерные войска', 'Челябинск', 'ранен', '1943-06-05');
INSERT INTO public.soldier VALUES (237, 'Матвиенко Иван Осипович', 1920, 'мужской', 'красноармеец', 'пехота', 'Омск', 'жив', '1944-11-22');
INSERT INTO public.soldier VALUES (238, 'Полтавцев Дмитрий Филиппович', 1925, 'мужской', 'сержант', 'танковые войска', 'Иваново', 'жив', '1944-10-28');
INSERT INTO public.soldier VALUES (239, 'Абденанова Алиме Сеит-Османовна', 1924, 'женский', 'красноармеец', 'разведка', 'Киев', 'убит', '1942-12-20');
INSERT INTO public.soldier VALUES (240, 'Липчанский Иван Карпович', 1912, 'мужской', 'гвардии красноармеец', 'пехота', 'Красноярск', 'жив', '1943-12-28');
INSERT INTO public.soldier VALUES (241, 'Вайнер Михаил Абрамович', 1910, 'мужской', 'гвардии красноармеец', 'пехота', 'Иваново', 'убит', '1944-02-08');
INSERT INTO public.soldier VALUES (242, 'Степанов Иван Фёдорович', 1911, 'мужской', 'красноармеец', 'артиллерия', 'Тамбов', 'жив', '1942-01-01');
INSERT INTO public.soldier VALUES (243, 'Молодцов Александр Семёнович', 1923, 'мужской', 'красноармеец', 'связисты', 'Курск', 'убит', '1942-09-13');
INSERT INTO public.soldier VALUES (244, 'Видонов Василий Иванович', 1918, 'мужской', 'красноармеец', 'пехота', 'Ростов-на-Дону', 'жив', '1940-12-21');


--
-- Data for Name: soldier_medal; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.soldier_medal VALUES (12, 1, '1943-08-06');
INSERT INTO public.soldier_medal VALUES (13, 1, '1944-04-02');
INSERT INTO public.soldier_medal VALUES (12, 2, '1944-10-13');
INSERT INTO public.soldier_medal VALUES (12, 3, '1944-09-24');
INSERT INTO public.soldier_medal VALUES (99, 3, '1944-11-03');
INSERT INTO public.soldier_medal VALUES (30, 4, '1943-07-16');
INSERT INTO public.soldier_medal VALUES (99, 4, '1944-07-04');
INSERT INTO public.soldier_medal VALUES (30, 5, '1945-01-01');
INSERT INTO public.soldier_medal VALUES (32, 6, '1945-02-03');
INSERT INTO public.soldier_medal VALUES (103, 7, '1942-09-01');
INSERT INTO public.soldier_medal VALUES (12, 8, '1945-12-09');
INSERT INTO public.soldier_medal VALUES (34, 8, '1946-01-13');
INSERT INTO public.soldier_medal VALUES (30, 8, '1945-01-01');
INSERT INTO public.soldier_medal VALUES (34, 9, '1945-10-14');
INSERT INTO public.soldier_medal VALUES (13, 10, '1945-03-24');
INSERT INTO public.soldier_medal VALUES (99, 10, '1945-06-02');
INSERT INTO public.soldier_medal VALUES (30, 10, '1944-01-01');
INSERT INTO public.soldier_medal VALUES (32, 10, '1940-01-01');
INSERT INTO public.soldier_medal VALUES (18, 10, '1941-08-13');
INSERT INTO public.soldier_medal VALUES (19, 10, '1941-09-16');
INSERT INTO public.soldier_medal VALUES (20, 10, '1944-11-05');
INSERT INTO public.soldier_medal VALUES (21, 10, '1942-04-03');
INSERT INTO public.soldier_medal VALUES (22, 10, '1942-04-03');
INSERT INTO public.soldier_medal VALUES (66, 10, '1941-08-13');
INSERT INTO public.soldier_medal VALUES (67, 10, '1942-06-14');
INSERT INTO public.soldier_medal VALUES (68, 10, '1944-07-22');
INSERT INTO public.soldier_medal VALUES (36, 10, '1945-05-29');
INSERT INTO public.soldier_medal VALUES (207, 10, '1945-09-08');
INSERT INTO public.soldier_medal VALUES (4, 10, '1957-01-30');
INSERT INTO public.soldier_medal VALUES (15, 10, '1990-05-05');
INSERT INTO public.soldier_medal VALUES (187, 10, '1990-05-05');
INSERT INTO public.soldier_medal VALUES (189, 10, '1944-02-04');
INSERT INTO public.soldier_medal VALUES (190, 10, '1943-05-24');
INSERT INTO public.soldier_medal VALUES (34, 11, '1945-09-27');
INSERT INTO public.soldier_medal VALUES (187, 11, '1943-07-22');
INSERT INTO public.soldier_medal VALUES (21, 11, '1942-06-02');
INSERT INTO public.soldier_medal VALUES (213, 1, '1942-10-07');
INSERT INTO public.soldier_medal VALUES (214, 1, '1943-03-31');
INSERT INTO public.soldier_medal VALUES (215, 1, '1944-08-05');
INSERT INTO public.soldier_medal VALUES (229, 7, '1943-02-15');
INSERT INTO public.soldier_medal VALUES (231, 1, '1943-06-11');
INSERT INTO public.soldier_medal VALUES (235, 3, '1945-06-08');
INSERT INTO public.soldier_medal VALUES (236, 1, '1945-02-10');
INSERT INTO public.soldier_medal VALUES (237, 7, '1945-07-23');
INSERT INTO public.soldier_medal VALUES (240, 10, '1945-06-29');


--
-- Name: equipment_audit_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.equipment_audit_id_seq', 1, false);


--
-- Name: military_service_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.military_service_id_seq', 261, true);


--
-- Name: schema_migrations_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.schema_migrations_id_seq', 1, true);


--
-- Name: battle_enemy_unit battle_enemy_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_enemy_unit
    ADD CONSTRAINT battle_enemy_unit_pkey PRIMARY KEY (battle_id, enemy_unit_id);


--
-- Name: battle_military_unit battle_military_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_military_unit
    ADD CONSTRAINT battle_military_unit_pkey PRIMARY KEY (battle_id, unit_id);


--
-- Name: battle battle_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle
    ADD CONSTRAINT battle_pkey PRIMARY KEY (id);


--
-- Name: enemy_unit enemy_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.enemy_unit
    ADD CONSTRAINT enemy_unit_pkey PRIMARY KEY (id);


--
-- Name: equipment_assignment equipment_assignment_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_assignment
    ADD CONSTRAINT equipment_assignment_pkey PRIMARY KEY (id);


--
-- Name: equipment_audit equipment_audit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_audit
    ADD CONSTRAINT equipment_audit_pkey PRIMARY KEY (id);


--
-- Name: equipment equipment_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment
    ADD CONSTRAINT equipment_pkey PRIMARY KEY (id);


--
-- Name: medal medal_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.medal
    ADD CONSTRAINT medal_pkey PRIMARY KEY (id);


--
-- Name: military_service military_service_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_service
    ADD CONSTRAINT military_service_pkey PRIMARY KEY (id);


--
-- Name: military_unit military_unit_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_unit
    ADD CONSTRAINT military_unit_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_version_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_version_key UNIQUE (version);


--
-- Name: soldier_medal soldier_medal_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.soldier_medal
    ADD CONSTRAINT soldier_medal_pkey PRIMARY KEY (soldier_id, medal_id);


--
-- Name: soldier soldier_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.soldier
    ADD CONSTRAINT soldier_pkey PRIMARY KEY (id);


--
-- Name: idx_battle_date; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_battle_date ON public.battle USING btree (start_date, end_date);


--
-- Name: idx_destruction_date; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_destruction_date ON public.enemy_unit USING btree (destruction_date);


--
-- Name: idx_enemy_commanders; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_enemy_commanders ON public.enemy_unit USING hash (commander);


--
-- Name: idx_enemy_location; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_enemy_location ON public.enemy_unit USING btree (location);


--
-- Name: idx_enemy_unit_type; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_enemy_unit_type ON public.enemy_unit USING btree (unit_type);


--
-- Name: idx_soldier_name; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_soldier_name ON public.soldier USING btree (full_name);


--
-- Name: battle_enemy_unit battle_enemy_unit_battle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_enemy_unit
    ADD CONSTRAINT battle_enemy_unit_battle_id_fkey FOREIGN KEY (battle_id) REFERENCES public.battle(id);


--
-- Name: battle_enemy_unit battle_enemy_unit_enemy_unit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_enemy_unit
    ADD CONSTRAINT battle_enemy_unit_enemy_unit_id_fkey FOREIGN KEY (enemy_unit_id) REFERENCES public.enemy_unit(id);


--
-- Name: battle_military_unit battle_military_unit_battle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_military_unit
    ADD CONSTRAINT battle_military_unit_battle_id_fkey FOREIGN KEY (battle_id) REFERENCES public.battle(id) ON DELETE CASCADE;


--
-- Name: battle_military_unit battle_military_unit_unit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.battle_military_unit
    ADD CONSTRAINT battle_military_unit_unit_id_fkey FOREIGN KEY (unit_id) REFERENCES public.military_unit(id) ON DELETE CASCADE;


--
-- Name: equipment_assignment equipment_assignment_equipment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_assignment
    ADD CONSTRAINT equipment_assignment_equipment_id_fkey FOREIGN KEY (equipment_id) REFERENCES public.equipment(id);


--
-- Name: equipment_assignment equipment_assignment_soldier_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_assignment
    ADD CONSTRAINT equipment_assignment_soldier_id_fkey FOREIGN KEY (soldier_id) REFERENCES public.soldier(id);


--
-- Name: equipment equipment_unit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment
    ADD CONSTRAINT equipment_unit_id_fkey FOREIGN KEY (unit_id) REFERENCES public.military_unit(id);


--
-- Name: military_service military_service_soldier_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_service
    ADD CONSTRAINT military_service_soldier_id_fkey FOREIGN KEY (soldier_id) REFERENCES public.soldier(id);


--
-- Name: military_service military_service_unit_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.military_service
    ADD CONSTRAINT military_service_unit_id_fkey FOREIGN KEY (unit_id) REFERENCES public.military_unit(id);


--
-- Name: soldier_medal soldier_medal_medal_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.soldier_medal
    ADD CONSTRAINT soldier_medal_medal_id_fkey FOREIGN KEY (medal_id) REFERENCES public.medal(id);


--
-- Name: soldier_medal soldier_medal_soldier_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.soldier_medal
    ADD CONSTRAINT soldier_medal_soldier_id_fkey FOREIGN KEY (soldier_id) REFERENCES public.soldier(id);


--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: pg_database_owner
--

GRANT ALL ON SCHEMA public TO sql_runner;


--
-- Name: TABLE battle; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.battle TO sql_runner;


--
-- Name: TABLE battle_enemy_unit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.battle_enemy_unit TO sql_runner;


--
-- Name: TABLE battle_military_unit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.battle_military_unit TO sql_runner;


--
-- Name: TABLE enemy_unit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.enemy_unit TO sql_runner;


--
-- Name: TABLE equipment; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.equipment TO sql_runner;


--
-- Name: TABLE equipment_assignment; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.equipment_assignment TO sql_runner;


--
-- Name: TABLE equipment_audit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.equipment_audit TO sql_runner;


--
-- Name: SEQUENCE equipment_audit_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON SEQUENCE public.equipment_audit_id_seq TO sql_runner;


--
-- Name: SEQUENCE military_service_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON SEQUENCE public.military_service_id_seq TO sql_runner;


--
-- Name: TABLE medal; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.medal TO sql_runner;


--
-- Name: TABLE military_service; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.military_service TO sql_runner;


--
-- Name: TABLE military_unit; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.military_unit TO sql_runner;


--
-- Name: TABLE schema_migrations; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.schema_migrations TO sql_runner;


--
-- Name: SEQUENCE schema_migrations_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON SEQUENCE public.schema_migrations_id_seq TO sql_runner;


--
-- Name: TABLE soldier; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.soldier TO sql_runner;


--
-- Name: TABLE soldier_medal; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.soldier_medal TO sql_runner;


--
-- Name: DEFAULT PRIVILEGES FOR SEQUENCES; Type: DEFAULT ACL; Schema: public; Owner: postgres
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON SEQUENCES  TO sql_runner;


--
-- Name: DEFAULT PRIVILEGES FOR TABLES; Type: DEFAULT ACL; Schema: public; Owner: postgres
--

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public GRANT ALL ON TABLES  TO sql_runner;


--
-- PostgreSQL database dump complete
--


INSERT INTO public.schema_migrations (version) VALUES ('002_battle_military_unit.sql');

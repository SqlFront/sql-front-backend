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

--
-- Name: game_hidden; Type: SCHEMA; Schema: -; Owner: postgres
--

CREATE SCHEMA game_hidden;


ALTER SCHEMA game_hidden OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: battle; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.battle (
    id bigint NOT NULL,
    battle_name character varying NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    location character varying NOT NULL,
    result character varying NOT NULL,
    importance_level character varying,
    outcome character varying(32) DEFAULT 'победа СССР'::character varying NOT NULL,
    CONSTRAINT battle_importance_level_check CHECK (((importance_level)::text = ANY (ARRAY[('стратегическая'::character varying)::text, ('фронтовая'::character varying)::text, ('тактическая'::character varying)::text]))),
    CONSTRAINT battle_outcome_check CHECK (((outcome)::text = ANY ((ARRAY['победа СССР'::character varying, 'поражение СССР'::character varying, 'тактическая ничья'::character varying])::text[])))
);


ALTER TABLE game_hidden.battle OWNER TO postgres;

--
-- Name: battle_enemy_unit; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.battle_enemy_unit (
    battle_id bigint NOT NULL,
    enemy_unit_id bigint NOT NULL
);


ALTER TABLE game_hidden.battle_enemy_unit OWNER TO postgres;

--
-- Name: battle_military_unit; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.battle_military_unit (
    battle_id bigint NOT NULL,
    unit_id bigint NOT NULL
);


ALTER TABLE game_hidden.battle_military_unit OWNER TO postgres;

--
-- Name: enemy_unit; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.enemy_unit (
    id bigint NOT NULL,
    unit_name character varying NOT NULL,
    unit_type character varying NOT NULL,
    commander character varying NOT NULL,
    location character varying NOT NULL,
    formation_date date NOT NULL,
    destruction_date date,
    CONSTRAINT enemy_unit_unit_type_check CHECK (((unit_type)::text = ANY (ARRAY[('танковая'::character varying)::text, ('пехотная'::character varying)::text, ('авиационная'::character varying)::text, ('СС'::character varying)::text, ('артиллерийская'::character varying)::text, ('резервная'::character varying)::text])))
);


ALTER TABLE game_hidden.enemy_unit OWNER TO postgres;

--
-- Name: equipment; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.equipment (
    id bigint NOT NULL,
    unit_id bigint,
    equipment_type character varying NOT NULL,
    item_name character varying NOT NULL,
    quantity integer NOT NULL,
    last_replenishment date NOT NULL
);


ALTER TABLE game_hidden.equipment OWNER TO postgres;

--
-- Name: equipment_assignment; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.equipment_assignment (
    id bigint NOT NULL,
    soldier_id bigint,
    equipment_id bigint,
    issue_date date NOT NULL,
    quantity integer NOT NULL
);


ALTER TABLE game_hidden.equipment_assignment OWNER TO postgres;

--
-- Name: medal; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.medal (
    id bigint NOT NULL,
    medal_name character varying NOT NULL,
    establishment_date date NOT NULL,
    award_criteria text
);


ALTER TABLE game_hidden.medal OWNER TO postgres;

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
-- Name: military_service; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.military_service (
    id bigint DEFAULT nextval('public.military_service_id_seq'::regclass) NOT NULL,
    soldier_id bigint,
    unit_id bigint,
    start_date date NOT NULL,
    end_date date
);


ALTER TABLE game_hidden.military_service OWNER TO postgres;

--
-- Name: military_unit; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.military_unit (
    id bigint NOT NULL,
    unit_name character varying NOT NULL,
    unit_type character varying NOT NULL,
    location character varying NOT NULL,
    formation_date date NOT NULL,
    combat_efficiency numeric
);


ALTER TABLE game_hidden.military_unit OWNER TO postgres;

--
-- Name: soldier; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.soldier (
    id bigint NOT NULL,
    full_name character varying NOT NULL,
    birth_year integer NOT NULL,
    gender character varying,
    rank character varying NOT NULL,
    branch character varying NOT NULL,
    enlistment_city character varying NOT NULL,
    status character varying,
    enlistment_date date NOT NULL,
    specialty character varying,
    CONSTRAINT soldier_gender_check CHECK (((gender)::text = ANY (ARRAY[('мужской'::character varying)::text, ('женский'::character varying)::text]))),
    CONSTRAINT soldier_status_check CHECK (((status)::text = ANY (ARRAY[('жив'::character varying)::text, ('убит'::character varying)::text, ('пропал без вести'::character varying)::text, ('ранен'::character varying)::text])))
);


ALTER TABLE game_hidden.soldier OWNER TO postgres;

--
-- Name: soldier_medal; Type: TABLE; Schema: game_hidden; Owner: postgres
--

CREATE TABLE game_hidden.soldier_medal (
    soldier_id bigint NOT NULL,
    medal_id bigint NOT NULL,
    award_date date NOT NULL
);


ALTER TABLE game_hidden.soldier_medal OWNER TO postgres;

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
    outcome character varying(32) DEFAULT 'победа СССР'::character varying NOT NULL,
    CONSTRAINT battle_importance_level_check CHECK (((importance_level)::text = ANY (ARRAY[('стратегическая'::character varying)::text, ('фронтовая'::character varying)::text, ('тактическая'::character varying)::text]))),
    CONSTRAINT battle_outcome_check CHECK (((outcome)::text = ANY ((ARRAY['победа СССР'::character varying, 'поражение СССР'::character varying, 'тактическая ничья'::character varying])::text[])))
);


ALTER TABLE public.battle OWNER TO postgres;

--
-- Name: COLUMN battle.outcome; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.battle.outcome IS 'Исход сражения: победа СССР, поражение СССР, тактическая ничья';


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
    unit_type character varying NOT NULL,
    commander character varying NOT NULL,
    location character varying NOT NULL,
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
-- Name: COLUMN enemy_unit.destruction_date; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.enemy_unit.destruction_date IS 'Дата разгрома/ликвидации или капитуляции соединения (NULL — не было разгромлено в боях на советско-германском фронте)';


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
    specialty character varying,
    CONSTRAINT soldier_gender_check CHECK (((gender)::text = ANY (ARRAY[('мужской'::character varying)::text, ('женский'::character varying)::text]))),
    CONSTRAINT soldier_status_check CHECK (((status)::text = ANY (ARRAY[('жив'::character varying)::text, ('убит'::character varying)::text, ('пропал без вести'::character varying)::text, ('ранен'::character varying)::text])))
);


ALTER TABLE public.soldier OWNER TO postgres;

--
-- Name: COLUMN soldier.specialty; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.soldier.specialty IS 'Воинская специальность или должность';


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
-- Data for Name: battle; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.battle VALUES (1, 'Оборона Брестской крепости', '1941-06-22', '1941-06-29', 'Брест', 'сдерживание противника', 'стратегическая', 'тактическая ничья');
INSERT INTO game_hidden.battle VALUES (2, 'Битва за Москву', '1941-09-30', '1942-04-20', 'Москва', 'победа СССР', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (3, 'Сталинградская битва', '1942-07-17', '1943-02-02', 'Сталинград', 'окружение армии Паулюса', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (4, 'Курская битва', '1943-07-05', '1943-08-23', 'Курск', 'разгром немецких танковых сил', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (5, 'Операция "Багратион"', '1944-06-23', '1944-08-29', 'Белоруссия', 'освобождение Белоруссии', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (6, 'Блокада Ленинграда', '1941-09-08', '1944-01-27', 'Ленинград', 'прорыв блокады', 'фронтовая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (7, 'Оборона Севастополя', '1941-10-30', '1942-07-04', 'Севастополь', 'временная потеря города', 'тактическая', 'поражение СССР');
INSERT INTO game_hidden.battle VALUES (8, 'Битва за Берлин', '1945-04-16', '1945-05-08', 'Берлин', 'взятие столицы Рейха', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (9, 'Висло-Одерская операция', '1945-01-12', '1945-02-03', 'Польша', 'освобождение Польши', 'фронтовая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (10, 'Будапештская операция', '1944-10-29', '1945-02-13', 'Венгрия', 'капитуляция гарнизона', 'тактическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (11, 'Ржевская битва', '1942-01-08', '1943-03-31', 'Ржев', 'тактическая победа вермахта', 'фронтовая', 'поражение СССР');
INSERT INTO game_hidden.battle VALUES (12, 'Оборона Заполярья', '1941-06-29', '1944-10-01', 'Мурманск', 'срыв плана "Серебряная лисица"', 'тактическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (13, 'Харьковская операция', '1942-05-12', '1942-05-28', 'Харьков', 'окружение советских войск', 'фронтовая', 'поражение СССР');
INSERT INTO game_hidden.battle VALUES (14, 'Смоленское сражение', '1941-07-10', '1941-09-10', 'Смоленск', 'задержка наступления на Москву', 'стратегическая', 'тактическая ничья');
INSERT INTO game_hidden.battle VALUES (15, 'Битва за Днепр', '1943-08-26', '1943-12-23', 'Днепр', 'освобождение Киева', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (17, 'Таллинский переход', '1941-08-27', '1941-08-30', 'Балтийское море', 'эвакуация флота', 'тактическая', 'тактическая ничья');
INSERT INTO game_hidden.battle VALUES (18, 'Демянская операция', '1942-02-20', '1942-05-20', 'Новгородская обл.', 'окружение демянской группировки', 'фронтовая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (19, 'Прорыв блокады Ленинграда', '1943-01-12', '1943-01-30', 'Ленинград', 'операция "Искра"', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (20, 'Корсунь-Шевченковская операция', '1944-01-24', '1944-02-17', 'Украина', 'разгром группировки вермахта', 'фронтовая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (21, 'Битва за Воронеж', '1942-06-28', '1943-01-25', 'Воронеж', 'освобождение города', 'фронтовая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (22, 'Керченско-Эльтигенская операция', '1943-10-31', '1943-12-11', 'Керчь', 'плацдарм для Крыма', 'тактическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (23, 'Балатонская операция', '1945-03-06', '1945-03-15', 'Венгрия', 'отражение контрудара', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (24, 'Восточно-Прусская операция', '1945-01-13', '1945-04-25', 'Кёнигсберг', 'ликвидация группировки', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (25, 'Маньчжурская операция', '1945-08-09', '1945-09-02', 'Маньчжурия', 'разгром Квантунской армии', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (26, 'Битва за Кавказ', '1942-07-25', '1943-10-09', 'Кавказ', 'освобождение нефтяных районов', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (27, 'Оборона Тулы', '1941-10-24', '1941-12-05', 'Тула', 'срыв плана окружения Москвы', 'фронтовая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (29, 'Пражская операция', '1945-05-06', '1945-05-11', 'Прага', 'освобождение Чехословакии', 'фронтовая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (30, 'Битва при Дебрецене', '1944-10-06', '1944-10-29', 'Венгрия', 'прорыв к Будапешту', 'тактическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (31, 'Операция "Уран"', '1942-11-19', '1943-02-02', 'Сталинград', 'окружение 6-й армии', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (32, 'Освобождение Киева', '1943-11-03', '1943-11-13', 'Киев', 'освобождение столицы УССР', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (33, 'Освобождение Минска', '1944-06-29', '1944-07-04', 'Минск', 'освобождение столицы БССР', 'стратегическая', 'победа СССР');
INSERT INTO game_hidden.battle VALUES (10001, 'Оборона скрытого рубежа', '1942-08-01', '1942-09-10', 'Сталинград', 'временный отход', 'тактическая', 'поражение СССР');
INSERT INTO game_hidden.battle VALUES (10002, 'Освобождение скрытого узла', '1944-03-01', '1944-03-20', 'Курск', 'успешное наступление', 'стратегическая', 'победа СССР');


--
-- Data for Name: battle_enemy_unit; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.battle_enemy_unit VALUES (3, 1);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 2);
INSERT INTO game_hidden.battle_enemy_unit VALUES (14, 5);
INSERT INTO game_hidden.battle_enemy_unit VALUES (8, 3);
INSERT INTO game_hidden.battle_enemy_unit VALUES (11, 9);
INSERT INTO game_hidden.battle_enemy_unit VALUES (20, 10);
INSERT INTO game_hidden.battle_enemy_unit VALUES (12, 11);
INSERT INTO game_hidden.battle_enemy_unit VALUES (18, 13);
INSERT INTO game_hidden.battle_enemy_unit VALUES (14, 14);
INSERT INTO game_hidden.battle_enemy_unit VALUES (3, 17);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 18);
INSERT INTO game_hidden.battle_enemy_unit VALUES (3, 19);
INSERT INTO game_hidden.battle_enemy_unit VALUES (6, 20);
INSERT INTO game_hidden.battle_enemy_unit VALUES (7, 21);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 22);
INSERT INTO game_hidden.battle_enemy_unit VALUES (3, 23);
INSERT INTO game_hidden.battle_enemy_unit VALUES (2, 24);
INSERT INTO game_hidden.battle_enemy_unit VALUES (26, 25);
INSERT INTO game_hidden.battle_enemy_unit VALUES (14, 26);
INSERT INTO game_hidden.battle_enemy_unit VALUES (18, 27);
INSERT INTO game_hidden.battle_enemy_unit VALUES (7, 28);
INSERT INTO game_hidden.battle_enemy_unit VALUES (26, 29);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 30);
INSERT INTO game_hidden.battle_enemy_unit VALUES (5, 32);
INSERT INTO game_hidden.battle_enemy_unit VALUES (18, 33);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 35);
INSERT INTO game_hidden.battle_enemy_unit VALUES (5, 36);
INSERT INTO game_hidden.battle_enemy_unit VALUES (30, 37);
INSERT INTO game_hidden.battle_enemy_unit VALUES (12, 38);
INSERT INTO game_hidden.battle_enemy_unit VALUES (20, 39);
INSERT INTO game_hidden.battle_enemy_unit VALUES (7, 40);
INSERT INTO game_hidden.battle_enemy_unit VALUES (3, 51);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 47);
INSERT INTO game_hidden.battle_enemy_unit VALUES (18, 53);
INSERT INTO game_hidden.battle_enemy_unit VALUES (24, 54);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 55);
INSERT INTO game_hidden.battle_enemy_unit VALUES (7, 56);
INSERT INTO game_hidden.battle_enemy_unit VALUES (20, 57);
INSERT INTO game_hidden.battle_enemy_unit VALUES (3, 58);
INSERT INTO game_hidden.battle_enemy_unit VALUES (26, 59);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 60);
INSERT INTO game_hidden.battle_enemy_unit VALUES (6, 50);
INSERT INTO game_hidden.battle_enemy_unit VALUES (2, 42);
INSERT INTO game_hidden.battle_enemy_unit VALUES (3, 43);
INSERT INTO game_hidden.battle_enemy_unit VALUES (11, 44);
INSERT INTO game_hidden.battle_enemy_unit VALUES (6, 45);
INSERT INTO game_hidden.battle_enemy_unit VALUES (5, 46);
INSERT INTO game_hidden.battle_enemy_unit VALUES (5, 49);
INSERT INTO game_hidden.battle_enemy_unit VALUES (26, 41);
INSERT INTO game_hidden.battle_enemy_unit VALUES (10, 61);
INSERT INTO game_hidden.battle_enemy_unit VALUES (1, 16);
INSERT INTO game_hidden.battle_enemy_unit VALUES (24, 8);
INSERT INTO game_hidden.battle_enemy_unit VALUES (4, 8);
INSERT INTO game_hidden.battle_enemy_unit VALUES (25, 62);
INSERT INTO game_hidden.battle_enemy_unit VALUES (31, 1);
INSERT INTO game_hidden.battle_enemy_unit VALUES (31, 19);
INSERT INTO game_hidden.battle_enemy_unit VALUES (32, 26);
INSERT INTO game_hidden.battle_enemy_unit VALUES (33, 6);
INSERT INTO game_hidden.battle_enemy_unit VALUES (33, 9);
INSERT INTO game_hidden.battle_enemy_unit VALUES (13, 9);
INSERT INTO game_hidden.battle_enemy_unit VALUES (13, 17);
INSERT INTO game_hidden.battle_enemy_unit VALUES (10001, 10002);
INSERT INTO game_hidden.battle_enemy_unit VALUES (10002, 10002);
INSERT INTO game_hidden.battle_enemy_unit VALUES (10001, 9);


--
-- Data for Name: battle_military_unit; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.battle_military_unit VALUES (1, 15);
INSERT INTO game_hidden.battle_military_unit VALUES (2, 1);
INSERT INTO game_hidden.battle_military_unit VALUES (2, 6);
INSERT INTO game_hidden.battle_military_unit VALUES (3, 2);
INSERT INTO game_hidden.battle_military_unit VALUES (3, 13);
INSERT INTO game_hidden.battle_military_unit VALUES (3, 18);
INSERT INTO game_hidden.battle_military_unit VALUES (3, 26);
INSERT INTO game_hidden.battle_military_unit VALUES (4, 5);
INSERT INTO game_hidden.battle_military_unit VALUES (4, 20);
INSERT INTO game_hidden.battle_military_unit VALUES (4, 23);
INSERT INTO game_hidden.battle_military_unit VALUES (4, 29);
INSERT INTO game_hidden.battle_military_unit VALUES (5, 3);
INSERT INTO game_hidden.battle_military_unit VALUES (5, 8);
INSERT INTO game_hidden.battle_military_unit VALUES (5, 9);
INSERT INTO game_hidden.battle_military_unit VALUES (6, 14);
INSERT INTO game_hidden.battle_military_unit VALUES (6, 19);
INSERT INTO game_hidden.battle_military_unit VALUES (6, 30);
INSERT INTO game_hidden.battle_military_unit VALUES (7, 12);
INSERT INTO game_hidden.battle_military_unit VALUES (8, 4);
INSERT INTO game_hidden.battle_military_unit VALUES (8, 8);
INSERT INTO game_hidden.battle_military_unit VALUES (9, 3);
INSERT INTO game_hidden.battle_military_unit VALUES (9, 4);
INSERT INTO game_hidden.battle_military_unit VALUES (10, 28);
INSERT INTO game_hidden.battle_military_unit VALUES (11, 1);
INSERT INTO game_hidden.battle_military_unit VALUES (11, 11);
INSERT INTO game_hidden.battle_military_unit VALUES (11, 15);
INSERT INTO game_hidden.battle_military_unit VALUES (12, 14);
INSERT INTO game_hidden.battle_military_unit VALUES (13, 17);
INSERT INTO game_hidden.battle_military_unit VALUES (14, 1);
INSERT INTO game_hidden.battle_military_unit VALUES (14, 19);
INSERT INTO game_hidden.battle_military_unit VALUES (15, 2);
INSERT INTO game_hidden.battle_military_unit VALUES (15, 21);
INSERT INTO game_hidden.battle_military_unit VALUES (17, 15);
INSERT INTO game_hidden.battle_military_unit VALUES (18, 7);
INSERT INTO game_hidden.battle_military_unit VALUES (18, 14);
INSERT INTO game_hidden.battle_military_unit VALUES (19, 7);
INSERT INTO game_hidden.battle_military_unit VALUES (20, 3);
INSERT INTO game_hidden.battle_military_unit VALUES (20, 17);
INSERT INTO game_hidden.battle_military_unit VALUES (21, 2);
INSERT INTO game_hidden.battle_military_unit VALUES (22, 16);
INSERT INTO game_hidden.battle_military_unit VALUES (23, 8);
INSERT INTO game_hidden.battle_military_unit VALUES (23, 28);
INSERT INTO game_hidden.battle_military_unit VALUES (24, 9);
INSERT INTO game_hidden.battle_military_unit VALUES (24, 10);
INSERT INTO game_hidden.battle_military_unit VALUES (25, 25);
INSERT INTO game_hidden.battle_military_unit VALUES (26, 28);
INSERT INTO game_hidden.battle_military_unit VALUES (27, 22);
INSERT INTO game_hidden.battle_military_unit VALUES (29, 3);
INSERT INTO game_hidden.battle_military_unit VALUES (30, 28);
INSERT INTO game_hidden.battle_military_unit VALUES (4, 3);
INSERT INTO game_hidden.battle_military_unit VALUES (18, 17);
INSERT INTO game_hidden.battle_military_unit VALUES (29, 17);
INSERT INTO game_hidden.battle_military_unit VALUES (3, 21);
INSERT INTO game_hidden.battle_military_unit VALUES (31, 2);
INSERT INTO game_hidden.battle_military_unit VALUES (31, 21);
INSERT INTO game_hidden.battle_military_unit VALUES (31, 26);
INSERT INTO game_hidden.battle_military_unit VALUES (32, 3);
INSERT INTO game_hidden.battle_military_unit VALUES (32, 21);
INSERT INTO game_hidden.battle_military_unit VALUES (33, 8);
INSERT INTO game_hidden.battle_military_unit VALUES (33, 9);
INSERT INTO game_hidden.battle_military_unit VALUES (10001, 10002);
INSERT INTO game_hidden.battle_military_unit VALUES (10001, 10003);
INSERT INTO game_hidden.battle_military_unit VALUES (10001, 10006);
INSERT INTO game_hidden.battle_military_unit VALUES (10002, 10001);
INSERT INTO game_hidden.battle_military_unit VALUES (10002, 10005);
INSERT INTO game_hidden.battle_military_unit VALUES (10002, 10007);


--
-- Data for Name: enemy_unit; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.enemy_unit VALUES (1, '6-я армия', 'пехотная', 'Фридрих Паулюс', 'Сталинград', '1939-10-10', '1943-02-02');
INSERT INTO game_hidden.enemy_unit VALUES (3, '1-я танковая дивизия СС "Лейбштандарт Адольф Гитлер"', 'СС', 'Теодор Виш', 'Харьков', '1933-11-09', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (5, '56-й танковый корпус', 'танковая', 'Фердинанд Шааль', 'Ржев', '1941-02-01', '1944-06-22');
INSERT INTO game_hidden.enemy_unit VALUES (6, 'Группа армий "Центр"', 'пехотная', 'Гюнтер фон Клюге', 'Смоленск', '1941-06-22', '1945-04-28');
INSERT INTO game_hidden.enemy_unit VALUES (7, '502-й тяжёлый танковый батальон', 'танковая', 'Отто Кариус', 'Нарва', '1942-05-01', '1945-05-01');
INSERT INTO game_hidden.enemy_unit VALUES (8, 'Дивизия "Великая Германия"', 'пехотная', 'Вальтер Хёрнлайн', 'Курск', '1942-04-12', '1945-04-25');
INSERT INTO game_hidden.enemy_unit VALUES (9, '9-я армия', 'пехотная', 'Вальтер Модель', 'Ржев', '1940-05-15', '1945-04-20');
INSERT INTO game_hidden.enemy_unit VALUES (10, '5-я танковая дивизия СС "Викинг"', 'СС', 'Герберт Отто Гилле', 'Украина', '1940-12-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (12, '78-я штурмовая дивизия', 'пехотная', 'Ганс Траут', 'Орёл', '1942-08-01', '1944-07-03');
INSERT INTO game_hidden.enemy_unit VALUES (13, '502-й артиллерийский полк', 'артиллерийская', 'Фриц Штрахвиц', 'Демянск', '1941-06-22', '1944-02-28');
INSERT INTO game_hidden.enemy_unit VALUES (14, '3-я горнострелковая дивизия', 'пехотная', 'Юлиус Рингель', 'Кавказ', '1938-04-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (15, 'Боевая группа "Пайпер"', 'танковая', 'Йоахим Пайпер', 'Арденны', '1944-12-10', '1945-01-22');
INSERT INTO game_hidden.enemy_unit VALUES (16, 'Бранденбург-800', 'СС', 'Теодор фон Хиппель', 'Восточный фронт', '1939-10-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (17, 'Дивизия "Мёртвая голова"', 'СС', 'Теодор Эйке', 'Харьков', '1939-11-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (18, '505-й тяжёлый танковый батальон', 'танковая', 'Эрнст Баркман', 'Курск', '1943-01-01', '1945-04-01');
INSERT INTO game_hidden.enemy_unit VALUES (19, '4-я танковая армия', 'танковая', 'Герман Гот', 'Сталинград', '1941-02-01', '1943-02-02');
INSERT INTO game_hidden.enemy_unit VALUES (20, '16-я армия', 'пехотная', 'Эрнст Буш', 'Ленинград', '1939-10-01', '1944-06-22');
INSERT INTO game_hidden.enemy_unit VALUES (21, '11-я армия', 'пехотная', 'Эрих фон Манштейн', 'Крым', '1940-10-01', '1944-05-12');
INSERT INTO game_hidden.enemy_unit VALUES (22, '503-й тяжёлый танковый батальон', 'танковая', 'Клеменс Хетцель', 'Курск', '1942-05-01', '1945-04-16');
INSERT INTO game_hidden.enemy_unit VALUES (23, 'Дивизия СС "Дас Райх"', 'СС', 'Вальтер Крюгер', 'Харьков', '1939-10-10', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (24, 'Эскадра JG3 "Удет"', 'авиационная', 'Вальтер Даль', 'Сталинград', '1939-05-01', '1943-02-02');
INSERT INTO game_hidden.enemy_unit VALUES (25, '257-я пехотная дивизия', 'пехотная', 'Карл Шаландер', 'Кавказ', '1939-08-01', '1944-11-20');
INSERT INTO game_hidden.enemy_unit VALUES (26, 'Группа армий "Юг"', 'пехотная', 'Герд фон Рундштедт', 'Украина', '1941-06-22', '1944-09-01');
INSERT INTO game_hidden.enemy_unit VALUES (27, '17-я танковая дивизия', 'танковая', 'Ганс-Юрген фон Арним', 'Смоленск', '1940-11-01', '1944-08-01');
INSERT INTO game_hidden.enemy_unit VALUES (28, '22-я пехотная дивизия', 'пехотная', 'Фридрих-Вильгельм Мюллер', 'Крым', '1935-10-01', '1944-05-12');
INSERT INTO game_hidden.enemy_unit VALUES (29, '1-я горнострелковая дивизия', 'пехотная', 'Хуберт Ланц', 'Кавказ', '1938-04-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (30, '505-й инженерный батальон', 'СС', 'Вальтер Шимана', 'Курск', '1942-03-01', '1943-08-20');
INSERT INTO game_hidden.enemy_unit VALUES (31, 'Боевая группа "Фельдхернхалле"', 'танковая', 'Ульрих Клеман', 'Будапешт', '1944-09-01', '1945-02-11');
INSERT INTO game_hidden.enemy_unit VALUES (32, 'Эскадра KG55 "Гриф"', 'авиационная', 'Эрих Хоффман', 'Орёл', '1939-09-01', '1944-07-03');
INSERT INTO game_hidden.enemy_unit VALUES (33, '707-я пехотная дивизия', 'пехотная', 'Густав Хёне', 'Белоруссия', '1941-05-01', '1944-06-28');
INSERT INTO game_hidden.enemy_unit VALUES (36, '201-я охранная дивизия', 'пехотная', 'Альфред Якоби', 'Белоруссия', '1941-06-22', '1944-07-01');
INSERT INTO game_hidden.enemy_unit VALUES (37, 'Боевая группа "Шульц"', 'СС', 'Отто Шульц', 'Курляндия', '1944-10-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (38, '5-я горнострелковая дивизия', 'пехотная', 'Юлиус Рингель', 'Карелия', '1940-11-01', '1944-09-19');
INSERT INTO game_hidden.enemy_unit VALUES (39, '8-я танковая дивизия', 'танковая', 'Вернер Фрибе', 'Украина', '1939-10-01', '1944-03-20');
INSERT INTO game_hidden.enemy_unit VALUES (40, 'Эскадра KG53 "Легион Кондор"', 'авиационная', 'Герберт Илефельд', 'Крым', '1939-09-01', '1944-05-12');
INSERT INTO game_hidden.enemy_unit VALUES (41, '97-я егерская дивизия', 'пехотная', 'Эрих Рёпке', 'Кавказ', '1940-11-01', '1944-09-01');
INSERT INTO game_hidden.enemy_unit VALUES (42, '3-я танковая дивизия', 'танковая', 'Фридрих Кюн', 'Москва', '1935-10-01', '1943-03-20');
INSERT INTO game_hidden.enemy_unit VALUES (43, 'Эскадра KG76', 'авиационная', 'Вольфганг Швайкхард', 'Сталинград', '1939-09-01', '1943-02-02');
INSERT INTO game_hidden.enemy_unit VALUES (44, '299-я пехотная дивизия', 'пехотная', 'Йозеф Харпе', 'Ржев', '1940-02-01', '1944-06-28');
INSERT INTO game_hidden.enemy_unit VALUES (45, 'Дивизия СС "Нордланд"', 'СС', 'Фриц фон Шольц', 'Ленинград', '1943-03-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (46, '501-й тяжёлый танковый батальон', 'танковая', 'Эрих Лёве', 'Варшава', '1942-05-01', '1945-01-17');
INSERT INTO game_hidden.enemy_unit VALUES (47, '12-я танковая дивизия', 'танковая', 'Йозеф Харпе', 'Курск', '1940-10-01', '1944-08-20');
INSERT INTO game_hidden.enemy_unit VALUES (48, 'Эскадра JG51 "Мёльдерс"', 'авиационная', 'Вернер Мёльдерс', 'Смоленск', '1939-11-01', '1944-07-03');
INSERT INTO game_hidden.enemy_unit VALUES (50, 'Группа армий "Север"', 'пехотная', 'Вильгельм фон Лееб', 'Ленинград', '1941-06-22', '1944-01-01');
INSERT INTO game_hidden.enemy_unit VALUES (51, '10-я танковая дивизия', 'танковая', 'Фердинанд Шааль', 'Сталинград', '1939-04-01', '1943-02-02');
INSERT INTO game_hidden.enemy_unit VALUES (52, 'Эскадра KG4 "Генерал Вефер"', 'авиационная', 'Ганс-Йоахим Райнеке', 'Орёл', '1939-05-01', '1944-07-01');
INSERT INTO game_hidden.enemy_unit VALUES (53, '252-я пехотная дивизия', 'пехотная', 'Пауль Дрекман', 'Ржев', '1939-08-01', '1944-06-28');
INSERT INTO game_hidden.enemy_unit VALUES (54, 'Боевая группа "Штайнер"', 'танковая', 'Феликс Штайнер', 'Курляндия', '1944-10-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (55, 'Эскадра KG27 "Бёльке"', 'авиационная', 'Генрих фон Риттер', 'Курск', '1939-09-01', '1944-04-01');
INSERT INTO game_hidden.enemy_unit VALUES (56, '131-я пехотная дивизия', 'пехотная', 'Фридрих-Вильгельм Хёнике', 'Крым', '1940-10-01', '1944-05-12');
INSERT INTO game_hidden.enemy_unit VALUES (57, 'Дивизия СС "Флориан Гайер"', 'СС', 'Йоахим Райпе', 'Украина', '1943-06-01', '1945-04-20');
INSERT INTO game_hidden.enemy_unit VALUES (58, '23-я танковая дивизия', 'танковая', 'Ханс фон Бойнебург-Ленгсфельд', 'Сталинград', '1941-09-01', '1943-02-02');
INSERT INTO game_hidden.enemy_unit VALUES (59, 'Эскадра JG77 "Герц Ас"', 'авиационная', 'Йоханнес Штейнхофф', 'Кубань', '1939-05-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (60, '337-я пехотная дивизия', 'пехотная', 'Карл Бек-Беренс', 'Курск', '1941-12-01', '1944-08-20');
INSERT INTO game_hidden.enemy_unit VALUES (61, '18-я дивизия СС "Хорст Вессель"', 'СС', 'Август-Вильгельм Трабандт', 'Венгрия', '1944-01-25', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (2, 'Армейская группа "Кемпф"', 'танковая', 'Вернер Кемпф', 'Курск', '1943-03-01', '1943-08-20');
INSERT INTO game_hidden.enemy_unit VALUES (35, 'Эскадра StG2 "Иммельман"', 'авиационная', 'Ханс-Ульрих Рудель', 'Курск', '1943-01-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (4, 'Люфтваффе: эскадра JG52', 'авиационная', 'Герман Граф', 'Кубань', '1941-06-22', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (11, 'Эскадра JG54 "Зелёное сердце"', 'авиационная', 'Ханс Траутлофт', 'Ленинград', '1939-02-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (49, '205-я пехотная дивизия', 'пехотная', 'Эрнст Хааке', 'Белоруссия', '1939-08-01', '1945-05-08');
INSERT INTO game_hidden.enemy_unit VALUES (62, 'Квантунская армия', 'пехотная', 'Отодзо Ямада', 'Маньчжурия', '1919-04-12', '1945-09-02');
INSERT INTO game_hidden.enemy_unit VALUES (63, '19-я армия', 'резервная', 'Фридрих Визе', 'Франция', '1943-08-26', NULL);
INSERT INTO game_hidden.enemy_unit VALUES (64, '1-я парашютная армия', 'резервная', 'Курт Штудент', 'Нидерланды', '1944-09-04', NULL);
INSERT INTO game_hidden.enemy_unit VALUES (10001, 'Скрытая резервная дивизия', 'резервная', 'Ганс Шмидт', 'Рур', '1942-01-01', NULL);
INSERT INTO game_hidden.enemy_unit VALUES (10002, 'Скрытый танковый корпус', 'танковая', 'Отто Мюллер', 'Курск', '1942-04-01', '1945-05-08');


--
-- Data for Name: equipment; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.equipment VALUES (1, 1, 'оружие', 'Винтовка Мосина', 1200, '1942-03-01');
INSERT INTO game_hidden.equipment VALUES (3, 2, 'медицина', 'Аптечки полевые', 350, '1943-01-10');
INSERT INTO game_hidden.equipment VALUES (4, 2, 'артиллерия', '76-мм дивизионная пушка ЗИС-3', 24, '1942-11-10');
INSERT INTO game_hidden.equipment VALUES (5, 3, 'танки', 'Т-34', 58, '1943-07-05');
INSERT INTO game_hidden.equipment VALUES (7, 5, 'самолёты', 'Ил-2', 45, '1943-05-01');
INSERT INTO game_hidden.equipment VALUES (8, 6, 'реактивные снаряды', 'М-31', 1500, '1942-12-01');
INSERT INTO game_hidden.equipment VALUES (9, 7, 'инженерное', 'Сапёрная лопатка', 850, '1943-08-14');
INSERT INTO game_hidden.equipment VALUES (10, 8, 'танки', 'ИС-2', 42, '1944-10-01');
INSERT INTO game_hidden.equipment VALUES (11, 9, 'авиабомбы', 'ФАБ-100', 3200, '1943-09-05');
INSERT INTO game_hidden.equipment VALUES (12, 10, 'противотанковые', 'ПТРД', 68, '1944-02-28');
INSERT INTO game_hidden.equipment VALUES (13, 1, 'связь', 'Радиостанция РБМ', 15, '1942-05-10');
INSERT INTO game_hidden.equipment VALUES (14, 2, 'медицина', 'Плазменные флаконы', 480, '1943-12-01');
INSERT INTO game_hidden.equipment VALUES (20, 6, 'боеприпасы', 'Патроны 7.62 мм', 20000, '1942-12-01');
INSERT INTO game_hidden.equipment VALUES (6, 4, 'реактивная артиллерия', 'БМ-13 "Катюша"', 12, '1944-01-15');
INSERT INTO game_hidden.equipment VALUES (22, 12, 'миномёты', '82-мм батальонный миномёт БМ-37', 18, '1941-10-25');
INSERT INTO game_hidden.equipment VALUES (23, 12, 'миномёты', '50-мм ротный миномёт РМ-38', 24, '1942-04-12');
INSERT INTO game_hidden.equipment VALUES (2, 1, 'боеприпасы', 'Патроны 7.62 мм', 35000, '1941-11-18');
INSERT INTO game_hidden.equipment VALUES (15, 2, 'боеприпасы', 'Патроны 7.62 мм', 80000, '1942-07-22');
INSERT INTO game_hidden.equipment VALUES (16, 13, 'боеприпасы', 'Патроны 7.62 мм', 2500, '1942-09-14');
INSERT INTO game_hidden.equipment VALUES (17, 18, 'боеприпасы', 'Патроны 7.62 мм', 6000, '1942-06-18');
INSERT INTO game_hidden.equipment VALUES (18, 21, 'боеприпасы', 'Патроны 7.62 мм', 12000, '1942-10-08');
INSERT INTO game_hidden.equipment VALUES (19, 26, 'боеприпасы', 'Патроны 7.62 мм', 28000, '1942-08-25');
INSERT INTO game_hidden.equipment VALUES (21, 13, 'медицина', 'Аптечки полевые', 180, '1942-09-20');
INSERT INTO game_hidden.equipment VALUES (24, 12, 'медицина', 'Аптечки полевые', 220, '1941-12-03');
INSERT INTO game_hidden.equipment VALUES (25, 4, 'оружие', 'Снайперская винтовка СВТ-40', 85, '1943-04-05');
INSERT INTO game_hidden.equipment VALUES (26, 8, 'связь', 'Радиостанция РБМ-5', 22, '1943-05-18');
INSERT INTO game_hidden.equipment VALUES (27, 9, 'оружие', 'Пистолет-пулемёт ППШ-41', 140, '1943-01-10');
INSERT INTO game_hidden.equipment VALUES (28, 3, 'связь', 'Танковая радиостанция 9-Р', 45, '1943-02-12');
INSERT INTO game_hidden.equipment VALUES (29, 5, 'медицина', 'Аптечки бортовые', 190, '1942-09-12');
INSERT INTO game_hidden.equipment VALUES (30, 23, 'инженерное', 'Миноискатель ВИМ-203', 64, '1943-06-02');
INSERT INTO game_hidden.equipment VALUES (31, 29, 'боеприпасы', 'Патроны 7.62 мм', 18000, '1943-05-14');
INSERT INTO game_hidden.equipment VALUES (32, 3, 'боеприпасы', 'Снаряды 76 мм', 4200, '1943-07-01');
INSERT INTO game_hidden.equipment VALUES (33, 20, 'медицина', 'Индивидуальный пакет ППИ-1', 310, '1943-06-15');
INSERT INTO game_hidden.equipment VALUES (34, 26, 'артиллерия', '45-мм противотанковая пушка', 16, '1942-07-18');
INSERT INTO game_hidden.equipment VALUES (35, 1, 'артиллерия', '122-мм гаубица М-30', 12, '1941-09-12');
INSERT INTO game_hidden.equipment VALUES (36, 1, 'боеприпасы', 'Патроны 7.62 мм (доп.)', 42000, '1942-05-28');
INSERT INTO game_hidden.equipment VALUES (37, 2, 'боеприпасы', 'Снаряды 76 мм', 15000, '1942-10-14');
INSERT INTO game_hidden.equipment VALUES (38, 12, 'боеприпасы', 'Патроны 7.62 мм', 22000, '1941-11-05');
INSERT INTO game_hidden.equipment VALUES (39, 13, 'боеприпасы', 'Патроны 7.62 мм (повтор.)', 3500, '1942-11-09');
INSERT INTO game_hidden.equipment VALUES (40, 21, 'боеприпасы', 'Реактивные снаряды М-13', 6000, '1943-01-20');
INSERT INTO game_hidden.equipment VALUES (41, 12, 'оружие', 'Винтовка СВТ-40', 320, '1941-10-18');
INSERT INTO game_hidden.equipment VALUES (42, 7, 'оружие', 'Пистолет-пулемёт ППШ-41', 480, '1942-04-02');
INSERT INTO game_hidden.equipment VALUES (43, 2, 'боеприпасы', 'Мины 82 мм', 26000, '1942-12-03');
INSERT INTO game_hidden.equipment VALUES (10001, 10002, 'артиллерия', '152-мм гаубица Д-1', 14, '1942-10-05');
INSERT INTO game_hidden.equipment VALUES (10002, 10002, 'боеприпасы', 'Снаряды 152 мм', 4500, '1942-10-08');
INSERT INTO game_hidden.equipment VALUES (10003, 10002, 'боеприпасы', 'Снаряды 152 мм (резерв)', 2800, '1942-12-10');
INSERT INTO game_hidden.equipment VALUES (10004, 10001, 'танки', 'КВ-1С', 35, '1943-06-15');
INSERT INTO game_hidden.equipment VALUES (10005, 10002, 'медицина', 'Скрытые аптечки полевые', 120, '1942-12-20');


--
-- Data for Name: equipment_assignment; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.equipment_assignment VALUES (1, 1, 1, '1942-03-02', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (2, 1, 2, '1942-03-02', 120);
INSERT INTO game_hidden.equipment_assignment VALUES (3, 2, 3, '1943-01-12', 5);
INSERT INTO game_hidden.equipment_assignment VALUES (4, 4, 5, '1943-07-10', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (5, 7, 4, '1942-11-15', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (6, 8, 25, '1943-04-10', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (7, 6, 7, '1943-05-05', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (8, 9, 9, '1943-08-15', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (9, 10, 26, '1943-07-10', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (10, 11, 27, '1944-09-10', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (11, 12, 12, '1944-03-01', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (12, 13, 28, '1943-02-15', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (13, 15, 29, '1942-09-15', 3);
INSERT INTO game_hidden.equipment_assignment VALUES (14, 7, 3, '1943-01-11', 2);
INSERT INTO game_hidden.equipment_assignment VALUES (15, 7, 14, '1943-01-12', 4);
INSERT INTO game_hidden.equipment_assignment VALUES (16, 2, 14, '1943-01-13', 3);
INSERT INTO game_hidden.equipment_assignment VALUES (17, 14, 41, '1941-10-25', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (18, 59, 42, '1943-06-15', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (19, 10, 26, '1945-01-20', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (20, 68, 40, '1943-02-01', 12);
INSERT INTO game_hidden.equipment_assignment VALUES (10001, 10007, 10001, '1943-01-12', 1);
INSERT INTO game_hidden.equipment_assignment VALUES (10002, 10007, 10002, '1942-10-20', 10);
INSERT INTO game_hidden.equipment_assignment VALUES (10003, 10009, 10005, '1943-01-12', 2);


--
-- Data for Name: medal; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.medal VALUES (1, 'Герой Советского Союза', '1934-04-16', 'За личные или коллективные заслуги перед государством');
INSERT INTO game_hidden.medal VALUES (2, 'Орден Красной Звезды', '1930-04-06', 'За большие заслуги в обороне СССР');
INSERT INTO game_hidden.medal VALUES (3, 'Медаль "За отвагу"', '1938-10-17', 'За личное мужество в бою');
INSERT INTO game_hidden.medal VALUES (4, 'Орден Отечественной войны', '1942-05-20', 'За храбрость в бою');
INSERT INTO game_hidden.medal VALUES (5, 'Медаль "За оборону Москвы"', '1944-05-01', 'Участникам обороны Москвы');
INSERT INTO game_hidden.medal VALUES (6, 'Медаль "За оборону Сталинграда"', '1942-12-22', 'Защитникам Сталинграда');
INSERT INTO game_hidden.medal VALUES (7, 'Орден Славы', '1943-11-08', 'За личный подвиг');
INSERT INTO game_hidden.medal VALUES (8, 'Медаль "Партизану Отечественной войны"', '1943-02-02', 'Партизанам и подпольщикам');
INSERT INTO game_hidden.medal VALUES (9, 'Орден Ушакова', '1944-03-03', 'За морские операции');
INSERT INTO game_hidden.medal VALUES (10, 'Медаль "За взятие Берлина"', '1945-06-09', 'Участникам штурма Берлина');


--
-- Data for Name: military_service; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.military_service VALUES (1, 1, 1, '1941-08-05', NULL);
INSERT INTO game_hidden.military_service VALUES (2, 2, 2, '1942-05-05', '1943-01-15');
INSERT INTO game_hidden.military_service VALUES (3, 3, 2, '1942-05-10', '1942-11-20');
INSERT INTO game_hidden.military_service VALUES (4, 4, 3, '1943-01-25', '1944-04-20');
INSERT INTO game_hidden.military_service VALUES (5, 5, 1, '1942-02-01', '1942-11-15');
INSERT INTO game_hidden.military_service VALUES (6, 6, 5, '1942-08-05', NULL);
INSERT INTO game_hidden.military_service VALUES (7, 7, 2, '1942-09-05', '1943-02-02');
INSERT INTO game_hidden.military_service VALUES (8, 8, 4, '1943-03-15', '1945-04-30');
INSERT INTO game_hidden.military_service VALUES (9, 9, 7, '1942-04-01', '1945-05-01');
INSERT INTO game_hidden.military_service VALUES (10, 10, 8, '1943-07-05', NULL);
INSERT INTO game_hidden.military_service VALUES (11, 11, 9, '1944-09-01', '1945-03-15');
INSERT INTO game_hidden.military_service VALUES (12, 12, 10, '1944-01-15', '1945-02-10');
INSERT INTO game_hidden.military_service VALUES (13, 13, 3, '1943-01-25', '1944-12-01');
INSERT INTO game_hidden.military_service VALUES (14, 14, 12, '1941-10-20', '1942-06-25');
INSERT INTO game_hidden.military_service VALUES (15, 15, 5, '1942-08-05', '1945-04-30');
INSERT INTO game_hidden.military_service VALUES (16, 16, 1, '1942-08-05', '1943-03-15');
INSERT INTO game_hidden.military_service VALUES (17, 17, 19, '1943-09-20', '1944-05-09');
INSERT INTO game_hidden.military_service VALUES (18, 18, 13, '1942-09-10', '1942-11-28');
INSERT INTO game_hidden.military_service VALUES (19, 19, 14, '1941-12-10', '1945-01-15');
INSERT INTO game_hidden.military_service VALUES (20, 20, 15, '1942-11-15', '1945-05-10');
INSERT INTO game_hidden.military_service VALUES (21, 21, 16, '1943-04-20', '1944-11-30');
INSERT INTO game_hidden.military_service VALUES (22, 22, 17, '1942-10-01', '1943-02-02');
INSERT INTO game_hidden.military_service VALUES (23, 23, 9, '1942-07-25', '1944-08-20');
INSERT INTO game_hidden.military_service VALUES (24, 24, 19, '1943-08-01', '1944-06-06');
INSERT INTO game_hidden.military_service VALUES (25, 25, 20, '1944-02-01', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (26, 26, 21, '1942-09-05', '1943-11-12');
INSERT INTO game_hidden.military_service VALUES (27, 27, 22, '1943-04-20', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (28, 28, 23, '1943-06-10', '1943-07-25');
INSERT INTO game_hidden.military_service VALUES (29, 29, 22, '1942-11-15', '1943-07-22');
INSERT INTO game_hidden.military_service VALUES (30, 30, 25, '1942-02-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (31, 31, 26, '1942-07-05', '1943-02-02');
INSERT INTO game_hidden.military_service VALUES (32, 32, 17, '1943-02-01', '1944-02-05');
INSERT INTO game_hidden.military_service VALUES (33, 33, 2, '1942-05-15', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (34, 34, 29, '1943-04-25', '1944-06-06');
INSERT INTO game_hidden.military_service VALUES (35, 35, 30, '1943-08-05', '1945-04-30');
INSERT INTO game_hidden.military_service VALUES (36, 36, 26, '1942-07-10', '1943-11-20');
INSERT INTO game_hidden.military_service VALUES (37, 37, 17, '1942-05-25', '1942-05-27');
INSERT INTO game_hidden.military_service VALUES (38, 38, 28, '1943-03-05', '1945-02-01');
INSERT INTO game_hidden.military_service VALUES (39, 39, 12, '1941-10-25', '1942-07-02');
INSERT INTO game_hidden.military_service VALUES (40, 40, 30, '1943-08-10', '1944-12-10');
INSERT INTO game_hidden.military_service VALUES (41, 41, 18, '1942-05-25', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (42, 42, 1, '1942-01-12', '1942-01-28');
INSERT INTO game_hidden.military_service VALUES (43, 43, 3, '1943-01-22', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (44, 44, 18, '1942-05-25', '1942-08-24');
INSERT INTO game_hidden.military_service VALUES (45, 45, 18, '1942-05-25', '1944-09-01');
INSERT INTO game_hidden.military_service VALUES (46, 46, 28, '1942-05-15', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (47, 47, 28, '1942-05-15', '1944-11-20');
INSERT INTO game_hidden.military_service VALUES (48, 48, 11, '1942-08-05', '1942-08-29');
INSERT INTO game_hidden.military_service VALUES (49, 49, 11, '1942-08-05', '1943-02-10');
INSERT INTO game_hidden.military_service VALUES (50, 50, 11, '1942-08-10', '1943-04-01');
INSERT INTO game_hidden.military_service VALUES (51, 51, 12, '1941-10-15', '1942-03-19');
INSERT INTO game_hidden.military_service VALUES (52, 52, 3, '1943-01-25', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (53, 53, 3, '1943-01-25', '1944-10-10');
INSERT INTO game_hidden.military_service VALUES (54, 54, 16, '1943-04-20', '1944-12-15');
INSERT INTO game_hidden.military_service VALUES (55, 55, 4, '1943-03-18', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (56, 56, 4, '1943-03-20', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (57, 57, 5, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (58, 58, 5, '1942-08-15', '1944-07-01');
INSERT INTO game_hidden.military_service VALUES (59, 59, 7, '1941-09-10', '1944-01-30');
INSERT INTO game_hidden.military_service VALUES (60, 60, 8, '1943-04-20', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (61, 61, 8, '1943-04-25', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (62, 62, 10, '1944-01-15', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (63, 63, 13, '1942-09-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (64, 64, 13, '1942-09-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (65, 65, 14, '1941-12-10', '1942-03-25');
INSERT INTO game_hidden.military_service VALUES (66, 66, 15, '1941-07-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (67, 67, 20, '1943-06-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (68, 68, 21, '1942-09-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (69, 69, 23, '1943-05-20', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (70, 70, 25, '1942-02-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (71, 71, 29, '1943-04-25', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (72, 72, 31, '1942-03-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (73, 73, 31, '1942-03-15', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10001, 10001, 10005, '1942-05-12', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10002, 10002, 10005, '1942-05-14', '1944-11-01');
INSERT INTO game_hidden.military_service VALUES (10003, 10003, 10006, '1942-06-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10004, 10004, 10006, '1942-06-12', '1944-08-20');
INSERT INTO game_hidden.military_service VALUES (10005, 10005, 10006, '1942-06-15', '1942-09-12');
INSERT INTO game_hidden.military_service VALUES (10006, 10006, 10001, '1941-06-28', '1944-07-05');
INSERT INTO game_hidden.military_service VALUES (10007, 10007, 10002, '1942-07-08', '1943-12-20');
INSERT INTO game_hidden.military_service VALUES (10009, 10009, 10002, '1942-07-08', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10010, 10010, 10002, '1942-07-12', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10008, 10008, 10003, '1942-02-15', '1942-08-25');
INSERT INTO game_hidden.military_service VALUES (10101, 10101, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10102, 10102, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10103, 10103, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10104, 10104, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10105, 10105, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10106, 10106, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10107, 10107, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10108, 10108, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10109, 10109, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10110, 10110, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10111, 10111, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10112, 10112, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10113, 10113, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10114, 10114, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10115, 10115, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10116, 10116, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10117, 10117, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10118, 10118, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10119, 10119, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10120, 10120, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10121, 10121, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10122, 10122, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10123, 10123, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10124, 10124, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10125, 10125, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10126, 10126, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10127, 10127, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10128, 10128, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10129, 10129, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10130, 10130, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10131, 10131, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10132, 10132, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10133, 10133, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10134, 10134, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10135, 10135, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10136, 10136, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10137, 10137, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10138, 10138, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10139, 10139, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10140, 10140, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10141, 10141, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10142, 10142, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10143, 10143, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10144, 10144, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10145, 10145, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10146, 10146, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10147, 10147, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10148, 10148, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10149, 10149, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10150, 10150, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10151, 10151, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10152, 10152, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10153, 10153, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10154, 10154, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10155, 10155, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10156, 10156, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10157, 10157, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10158, 10158, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10159, 10159, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10160, 10160, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10161, 10161, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10162, 10162, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10163, 10163, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10164, 10164, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10165, 10165, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10166, 10166, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10167, 10167, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10168, 10168, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10169, 10169, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10170, 10170, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10171, 10171, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10172, 10172, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10173, 10173, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10174, 10174, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10175, 10175, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10176, 10176, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10177, 10177, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10178, 10178, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10179, 10179, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10180, 10180, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10181, 10181, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10182, 10182, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10183, 10183, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10184, 10184, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10185, 10185, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10186, 10186, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10187, 10187, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10188, 10188, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10189, 10189, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10190, 10190, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10191, 10191, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10192, 10192, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10193, 10193, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10194, 10194, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10195, 10195, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10196, 10196, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10197, 10197, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10198, 10198, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10199, 10199, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10200, 10200, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10201, 10201, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10202, 10202, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10203, 10203, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10204, 10204, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10205, 10205, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10206, 10206, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10207, 10207, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10208, 10208, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10209, 10209, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10210, 10210, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10211, 10211, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10212, 10212, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10213, 10213, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10214, 10214, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10215, 10215, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10216, 10216, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10217, 10217, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10218, 10218, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10219, 10219, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10220, 10220, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10221, 10221, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10222, 10222, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10223, 10223, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10224, 10224, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10225, 10225, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10226, 10226, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10227, 10227, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10228, 10228, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10229, 10229, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10230, 10230, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10231, 10231, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10232, 10232, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10233, 10233, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10234, 10234, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10235, 10235, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10236, 10236, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10237, 10237, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10238, 10238, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10239, 10239, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10240, 10240, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10241, 10241, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10242, 10242, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10243, 10243, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10244, 10244, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10245, 10245, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10246, 10246, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10247, 10247, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10248, 10248, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10249, 10249, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10250, 10250, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10251, 10251, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10252, 10252, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10253, 10253, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10254, 10254, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10255, 10255, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10256, 10256, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10257, 10257, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10258, 10258, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10259, 10259, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10260, 10260, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10261, 10261, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10262, 10262, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10263, 10263, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10264, 10264, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10265, 10265, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10266, 10266, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10267, 10267, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10268, 10268, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10269, 10269, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10270, 10270, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10271, 10271, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10272, 10272, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10273, 10273, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10274, 10274, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10275, 10275, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10276, 10276, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10277, 10277, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10278, 10278, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10279, 10279, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10280, 10280, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10281, 10281, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10282, 10282, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10283, 10283, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10284, 10284, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10285, 10285, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10286, 10286, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10287, 10287, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10288, 10288, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10289, 10289, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10290, 10290, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10291, 10291, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10292, 10292, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10293, 10293, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10294, 10294, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10295, 10295, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10296, 10296, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10297, 10297, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10298, 10298, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10299, 10299, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10300, 10300, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10301, 10301, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10302, 10302, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10303, 10303, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10304, 10304, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10305, 10305, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10306, 10306, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10307, 10307, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10308, 10308, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10309, 10309, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10310, 10310, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10311, 10311, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10312, 10312, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10313, 10313, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10314, 10314, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10315, 10315, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10316, 10316, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10317, 10317, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10318, 10318, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10319, 10319, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10320, 10320, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10321, 10321, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10322, 10322, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10323, 10323, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10324, 10324, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10325, 10325, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10326, 10326, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10327, 10327, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10328, 10328, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10329, 10329, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10330, 10330, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10331, 10331, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10332, 10332, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10333, 10333, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10334, 10334, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10335, 10335, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10336, 10336, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10337, 10337, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10338, 10338, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10339, 10339, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10340, 10340, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10341, 10341, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10342, 10342, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10343, 10343, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10344, 10344, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10345, 10345, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10346, 10346, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10347, 10347, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10348, 10348, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10349, 10349, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10350, 10350, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10351, 10351, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10352, 10352, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10353, 10353, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10354, 10354, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10355, 10355, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10356, 10356, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10357, 10357, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10358, 10358, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10359, 10359, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10360, 10360, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10361, 10361, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10362, 10362, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10363, 10363, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10364, 10364, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10365, 10365, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10366, 10366, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10367, 10367, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10368, 10368, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10369, 10369, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10370, 10370, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10371, 10371, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10372, 10372, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10373, 10373, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10374, 10374, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10375, 10375, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10376, 10376, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10377, 10377, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10378, 10378, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10379, 10379, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10380, 10380, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10381, 10381, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10382, 10382, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10383, 10383, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10384, 10384, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10385, 10385, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10386, 10386, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10387, 10387, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10388, 10388, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10389, 10389, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10390, 10390, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10391, 10391, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10392, 10392, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10393, 10393, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10394, 10394, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10395, 10395, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10396, 10396, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10397, 10397, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10398, 10398, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10399, 10399, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10400, 10400, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10401, 10401, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10402, 10402, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10403, 10403, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10404, 10404, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10405, 10405, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10406, 10406, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10407, 10407, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10408, 10408, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10409, 10409, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10410, 10410, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10411, 10411, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10412, 10412, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10413, 10413, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10414, 10414, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10415, 10415, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10416, 10416, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10417, 10417, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10418, 10418, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10419, 10419, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10420, 10420, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10421, 10421, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10422, 10422, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10423, 10423, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10424, 10424, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10425, 10425, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10426, 10426, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10427, 10427, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10428, 10428, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10429, 10429, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10430, 10430, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10431, 10431, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10432, 10432, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10433, 10433, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10434, 10434, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10435, 10435, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10436, 10436, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10437, 10437, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10438, 10438, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10439, 10439, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10440, 10440, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10441, 10441, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10442, 10442, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10443, 10443, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10444, 10444, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10445, 10445, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10446, 10446, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10447, 10447, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10448, 10448, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10449, 10449, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10450, 10450, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10451, 10451, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10452, 10452, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10453, 10453, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10454, 10454, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10455, 10455, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10456, 10456, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10457, 10457, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10458, 10458, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10459, 10459, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10460, 10460, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10461, 10461, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10462, 10462, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10463, 10463, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10464, 10464, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10465, 10465, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10466, 10466, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10467, 10467, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10468, 10468, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10469, 10469, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10470, 10470, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10471, 10471, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10472, 10472, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10473, 10473, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10474, 10474, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10475, 10475, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10476, 10476, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10477, 10477, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10478, 10478, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10479, 10479, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10480, 10480, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10481, 10481, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10482, 10482, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10483, 10483, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10484, 10484, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10485, 10485, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10486, 10486, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10487, 10487, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10488, 10488, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10489, 10489, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10490, 10490, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10491, 10491, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10492, 10492, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10493, 10493, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10494, 10494, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10495, 10495, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10496, 10496, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10497, 10497, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10498, 10498, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10499, 10499, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10500, 10500, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10501, 10501, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10502, 10502, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10503, 10503, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10504, 10504, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10505, 10505, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10506, 10506, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10507, 10507, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10508, 10508, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10509, 10509, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10510, 10510, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10511, 10511, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10512, 10512, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10513, 10513, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10514, 10514, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10515, 10515, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10516, 10516, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10517, 10517, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10518, 10518, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10519, 10519, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10520, 10520, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10521, 10521, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10522, 10522, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10523, 10523, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10524, 10524, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10525, 10525, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10526, 10526, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10527, 10527, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10528, 10528, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10529, 10529, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10530, 10530, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10531, 10531, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10532, 10532, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10533, 10533, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10534, 10534, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10535, 10535, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10536, 10536, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10537, 10537, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10538, 10538, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10539, 10539, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10540, 10540, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10541, 10541, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10542, 10542, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10543, 10543, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10544, 10544, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10545, 10545, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10546, 10546, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10547, 10547, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10548, 10548, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10549, 10549, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10550, 10550, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10551, 10551, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10552, 10552, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10553, 10553, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10554, 10554, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10555, 10555, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10556, 10556, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10557, 10557, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10558, 10558, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10559, 10559, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10560, 10560, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10561, 10561, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10562, 10562, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10563, 10563, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10564, 10564, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10565, 10565, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10566, 10566, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10567, 10567, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10568, 10568, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10569, 10569, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10570, 10570, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10571, 10571, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10572, 10572, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10573, 10573, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10574, 10574, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10575, 10575, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10576, 10576, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10577, 10577, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10578, 10578, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10579, 10579, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10580, 10580, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10581, 10581, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10582, 10582, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10583, 10583, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10584, 10584, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10585, 10585, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10586, 10586, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10587, 10587, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10588, 10588, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10589, 10589, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10590, 10590, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10591, 10591, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10592, 10592, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10593, 10593, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10594, 10594, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10595, 10595, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10596, 10596, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10597, 10597, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10598, 10598, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10599, 10599, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (10600, 10600, 10007, '1942-08-10', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11001, 11001, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11002, 11002, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11003, 11003, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11004, 11004, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11005, 11005, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11006, 11006, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11007, 11007, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11008, 11008, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11009, 11009, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11010, 11010, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11011, 11011, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11012, 11012, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11013, 11013, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11014, 11014, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11015, 11015, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11016, 11016, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11017, 11017, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11018, 11018, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11019, 11019, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11020, 11020, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11021, 11021, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11022, 11022, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11023, 11023, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11024, 11024, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11025, 11025, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11026, 11026, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11027, 11027, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11028, 11028, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11029, 11029, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11030, 11030, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11031, 11031, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11032, 11032, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11033, 11033, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11034, 11034, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11035, 11035, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11036, 11036, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11037, 11037, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11038, 11038, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11039, 11039, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11040, 11040, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11041, 11041, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11042, 11042, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11043, 11043, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11044, 11044, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11045, 11045, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11046, 11046, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11047, 11047, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11048, 11048, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11049, 11049, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11050, 11050, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11051, 11051, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11052, 11052, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11053, 11053, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11054, 11054, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11055, 11055, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11056, 11056, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11057, 11057, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11058, 11058, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11059, 11059, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11060, 11060, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11061, 11061, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11062, 11062, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11063, 11063, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11064, 11064, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11065, 11065, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11066, 11066, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11067, 11067, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11068, 11068, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11069, 11069, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11070, 11070, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11071, 11071, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11072, 11072, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11073, 11073, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11074, 11074, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11075, 11075, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11076, 11076, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11077, 11077, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11078, 11078, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11079, 11079, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11080, 11080, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11081, 11081, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11082, 11082, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11083, 11083, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11084, 11084, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11085, 11085, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11086, 11086, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11087, 11087, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11088, 11088, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11089, 11089, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11090, 11090, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11091, 11091, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11092, 11092, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11093, 11093, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11094, 11094, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11095, 11095, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11096, 11096, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11097, 11097, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11098, 11098, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11099, 11099, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11100, 11100, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11101, 11101, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11102, 11102, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11103, 11103, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11104, 11104, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11105, 11105, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11106, 11106, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11107, 11107, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11108, 11108, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11109, 11109, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11110, 11110, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11111, 11111, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11112, 11112, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11113, 11113, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11114, 11114, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11115, 11115, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11116, 11116, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11117, 11117, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11118, 11118, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11119, 11119, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11120, 11120, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11121, 11121, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11122, 11122, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11123, 11123, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11124, 11124, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11125, 11125, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11126, 11126, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11127, 11127, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11128, 11128, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11129, 11129, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11130, 11130, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11131, 11131, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11132, 11132, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11133, 11133, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11134, 11134, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11135, 11135, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11136, 11136, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11137, 11137, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11138, 11138, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11139, 11139, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11140, 11140, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11141, 11141, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11142, 11142, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11143, 11143, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11144, 11144, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11145, 11145, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11146, 11146, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11147, 11147, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11148, 11148, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11149, 11149, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11150, 11150, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11151, 11151, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11152, 11152, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11153, 11153, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11154, 11154, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11155, 11155, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11156, 11156, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11157, 11157, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11158, 11158, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11159, 11159, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11160, 11160, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11161, 11161, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11162, 11162, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11163, 11163, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11164, 11164, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11165, 11165, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11166, 11166, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11167, 11167, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11168, 11168, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11169, 11169, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11170, 11170, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11171, 11171, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11172, 11172, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11173, 11173, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11174, 11174, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11175, 11175, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11176, 11176, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11177, 11177, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11178, 11178, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11179, 11179, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11180, 11180, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11181, 11181, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11182, 11182, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11183, 11183, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11184, 11184, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11185, 11185, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11186, 11186, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11187, 11187, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11188, 11188, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11189, 11189, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11190, 11190, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11191, 11191, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11192, 11192, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11193, 11193, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11194, 11194, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11195, 11195, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11196, 11196, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11197, 11197, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11198, 11198, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11199, 11199, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11200, 11200, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11201, 11201, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11202, 11202, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11203, 11203, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11204, 11204, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11205, 11205, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11206, 11206, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11207, 11207, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11208, 11208, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11209, 11209, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11210, 11210, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11211, 11211, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11212, 11212, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11213, 11213, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11214, 11214, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11215, 11215, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11216, 11216, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11217, 11217, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11218, 11218, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11219, 11219, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11220, 11220, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11221, 11221, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11222, 11222, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11223, 11223, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11224, 11224, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11225, 11225, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11226, 11226, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11227, 11227, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11228, 11228, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11229, 11229, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11230, 11230, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11231, 11231, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11232, 11232, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11233, 11233, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11234, 11234, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11235, 11235, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11236, 11236, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11237, 11237, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11238, 11238, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11239, 11239, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11240, 11240, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11241, 11241, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11242, 11242, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11243, 11243, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11244, 11244, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11245, 11245, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11246, 11246, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11247, 11247, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11248, 11248, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11249, 11249, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11250, 11250, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11251, 11251, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11252, 11252, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11253, 11253, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11254, 11254, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11255, 11255, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11256, 11256, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11257, 11257, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11258, 11258, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11259, 11259, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11260, 11260, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11261, 11261, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11262, 11262, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11263, 11263, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11264, 11264, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11265, 11265, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11266, 11266, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11267, 11267, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11268, 11268, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11269, 11269, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11270, 11270, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11271, 11271, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11272, 11272, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11273, 11273, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11274, 11274, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11275, 11275, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11276, 11276, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11277, 11277, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11278, 11278, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11279, 11279, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11280, 11280, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11281, 11281, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11282, 11282, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11283, 11283, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11284, 11284, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11285, 11285, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11286, 11286, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11287, 11287, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11288, 11288, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11289, 11289, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11290, 11290, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11291, 11291, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11292, 11292, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11293, 11293, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11294, 11294, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11295, 11295, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11296, 11296, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11297, 11297, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11298, 11298, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11299, 11299, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11300, 11300, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11301, 11301, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11302, 11302, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11303, 11303, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11304, 11304, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11305, 11305, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11306, 11306, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11307, 11307, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11308, 11308, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11309, 11309, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11310, 11310, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11311, 11311, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11312, 11312, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11313, 11313, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11314, 11314, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11315, 11315, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11316, 11316, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11317, 11317, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11318, 11318, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11319, 11319, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11320, 11320, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11321, 11321, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11322, 11322, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11323, 11323, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11324, 11324, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11325, 11325, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11326, 11326, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11327, 11327, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11328, 11328, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11329, 11329, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11330, 11330, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11331, 11331, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11332, 11332, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11333, 11333, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11334, 11334, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11335, 11335, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11336, 11336, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11337, 11337, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11338, 11338, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11339, 11339, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11340, 11340, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11341, 11341, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11342, 11342, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11343, 11343, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11344, 11344, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11345, 11345, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11346, 11346, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11347, 11347, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11348, 11348, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11349, 11349, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11350, 11350, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11351, 11351, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11352, 11352, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11353, 11353, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11354, 11354, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11355, 11355, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11356, 11356, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11357, 11357, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11358, 11358, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11359, 11359, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11360, 11360, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11361, 11361, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11362, 11362, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11363, 11363, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11364, 11364, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11365, 11365, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11366, 11366, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11367, 11367, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11368, 11368, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11369, 11369, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11370, 11370, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11371, 11371, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11372, 11372, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11373, 11373, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11374, 11374, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11375, 11375, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11376, 11376, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11377, 11377, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11378, 11378, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11379, 11379, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11380, 11380, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11381, 11381, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11382, 11382, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11383, 11383, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11384, 11384, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11385, 11385, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11386, 11386, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11387, 11387, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11388, 11388, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11389, 11389, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11390, 11390, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11391, 11391, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11392, 11392, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11393, 11393, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11394, 11394, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11395, 11395, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11396, 11396, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11397, 11397, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11398, 11398, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11399, 11399, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11400, 11400, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11401, 11401, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11402, 11402, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11403, 11403, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11404, 11404, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11405, 11405, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11406, 11406, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11407, 11407, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11408, 11408, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11409, 11409, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11410, 11410, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11411, 11411, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11412, 11412, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11413, 11413, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11414, 11414, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11415, 11415, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11416, 11416, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11417, 11417, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11418, 11418, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11419, 11419, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11420, 11420, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11421, 11421, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11422, 11422, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11423, 11423, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11424, 11424, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11425, 11425, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11426, 11426, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11427, 11427, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11428, 11428, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11429, 11429, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11430, 11430, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11431, 11431, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11432, 11432, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11433, 11433, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11434, 11434, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11435, 11435, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11436, 11436, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11437, 11437, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11438, 11438, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11439, 11439, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11440, 11440, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11441, 11441, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11442, 11442, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11443, 11443, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11444, 11444, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11445, 11445, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11446, 11446, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11447, 11447, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11448, 11448, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11449, 11449, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11450, 11450, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11451, 11451, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11452, 11452, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11453, 11453, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11454, 11454, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11455, 11455, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11456, 11456, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11457, 11457, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11458, 11458, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11459, 11459, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11460, 11460, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11461, 11461, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11462, 11462, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11463, 11463, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11464, 11464, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11465, 11465, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11466, 11466, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11467, 11467, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11468, 11468, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11469, 11469, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11470, 11470, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11471, 11471, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11472, 11472, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11473, 11473, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11474, 11474, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11475, 11475, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11476, 11476, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11477, 11477, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11478, 11478, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11479, 11479, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11480, 11480, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11481, 11481, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11482, 11482, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11483, 11483, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11484, 11484, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11485, 11485, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11486, 11486, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11487, 11487, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11488, 11488, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11489, 11489, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11490, 11490, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11491, 11491, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11492, 11492, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11493, 11493, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11494, 11494, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11495, 11495, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11496, 11496, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11497, 11497, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11498, 11498, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11499, 11499, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11500, 11500, 10008, '1945-04-05', '1945-05-09');
INSERT INTO game_hidden.military_service VALUES (11501, 11501, 10008, '1945-04-05', '1945-05-09');


--
-- Data for Name: military_unit; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.military_unit VALUES (1, '316-я стрелковая дивизия', 'пехота', 'Москва', '1941-07-15', 85.5);
INSERT INTO game_hidden.military_unit VALUES (2, '62-я армия', 'общевойсковая', 'Сталинград', '1942-05-01', 92.3);
INSERT INTO game_hidden.military_unit VALUES (3, '1-я гвардейская танковая армия', 'танковые войска', 'Курск', '1943-01-20', 95.0);
INSERT INTO game_hidden.military_unit VALUES (4, '150-я стрелковая дивизия', 'пехота', 'Берлин', '1943-03-12', 97.8);
INSERT INTO game_hidden.military_unit VALUES (5, '16-я воздушная армия', 'авиация', 'Курск', '1942-08-01', 88.9);
INSERT INTO game_hidden.military_unit VALUES (6, '7-я гвардейская миномётная дивизия', 'реактивная артиллерия', 'Москва', '1941-10-05', 90.5);
INSERT INTO game_hidden.military_unit VALUES (7, '2-я ударная армия', 'общевойсковая', 'Ленинград', '1941-09-01', 75.2);
INSERT INTO game_hidden.military_unit VALUES (9, '3-я воздушная армия', 'авиация', 'Орёл', '1942-07-20', 85.0);
INSERT INTO game_hidden.military_unit VALUES (10, '106-я стрелковая дивизия', 'пехота', 'Кёнигсберг', '1944-01-10', 89.3);
INSERT INTO game_hidden.military_unit VALUES (11, '14-я отдельная штрафная рота', 'пехота', 'Ржев', '1942-08-01', 65.8);
INSERT INTO game_hidden.military_unit VALUES (12, '1-я морская бригада', 'морская пехота', 'Севастополь', '1941-10-10', 82.4);
INSERT INTO game_hidden.military_unit VALUES (13, 'Отдельная медико-санитарная рота', 'медицинская', 'Сталинград', '1942-09-01', 91.7);
INSERT INTO game_hidden.military_unit VALUES (14, '88-й отдельный лыжный батальон', 'лыжные войска', 'Ленинград', '1941-12-01', 73.9);
INSERT INTO game_hidden.military_unit VALUES (15, '101-й полк НКВД', 'спецназ', 'Москва', '1941-06-25', 96.2);
INSERT INTO game_hidden.military_unit VALUES (16, '369-й отдельный батальон морской пехоты', 'морская пехота', 'Керчь', '1943-04-15', 88.9);
INSERT INTO game_hidden.military_unit VALUES (19, '28-я дивизия народного ополчения', 'пехота', 'Ленинград', '1941-07-10', 69.8);
INSERT INTO game_hidden.military_unit VALUES (20, 'Отдельный отряд собак-истребителей танков', 'спецназ', 'Курск', '1943-06-01', 82.4);
INSERT INTO game_hidden.military_unit VALUES (21, '37-й гвардейский миномётный полк', 'реактивная артиллерия', 'Сталинград', '1942-09-01', 96.5);
INSERT INTO game_hidden.military_unit VALUES (22, 'Отдельный батальон связи №45', 'связисты', 'Москва', '1941-10-15', 85.2);
INSERT INTO game_hidden.military_unit VALUES (23, '225-й отдельный инженерный батальон', 'инженерные войска', 'Курск', '1943-05-10', 89.7);
INSERT INTO game_hidden.military_unit VALUES (25, '101-й учебный полк', 'резерв', 'Новосибирск', '1942-02-01', 68.3);
INSERT INTO game_hidden.military_unit VALUES (26, '64-я стрелковая дивизия', 'пехота', 'Сталинград', '1942-07-01', 92.4);
INSERT INTO game_hidden.military_unit VALUES (28, '46-й гвардейский ночной бомбардировочный полк', 'авиация', 'Краснодар', '1942-05-10', 96.7);
INSERT INTO game_hidden.military_unit VALUES (29, '101-й инженерно-сапёрный батальон', 'инженерные войска', 'Курск', '1943-04-20', 89.5);
INSERT INTO game_hidden.military_unit VALUES (30, 'Отдельный отряд собак-миноискателей', 'спецназ', 'Ленинград', '1943-08-01', 81.3);
INSERT INTO game_hidden.military_unit VALUES (17, '1-й отдельный чехословацкий батальон', 'пехота', 'Харьков', '1942-01-30', 85.0);
INSERT INTO game_hidden.military_unit VALUES (8, '8-я гвардейская армия', 'общевойсковая', 'Берлин', '1943-04-12', 98.5);
INSERT INTO game_hidden.military_unit VALUES (18, '586-й женский истребительный авиаполк', 'авиация', 'Сталинград', '1942-05-20', 94.1);
INSERT INTO game_hidden.military_unit VALUES (31, '95-я запасная стрелковая бригада', 'резерв', 'Саратов', '1942-03-01', NULL);
INSERT INTO game_hidden.military_unit VALUES (10001, 'Скрытая 70-я стрелковая дивизия', 'пехота', 'Курск', '1941-06-22', 70.0);
INSERT INTO game_hidden.military_unit VALUES (10002, 'Скрытая 90-я танковая бригада', 'танковые войска', 'Сталинград', '1942-07-01', 90.0);
INSERT INTO game_hidden.military_unit VALUES (10003, 'Скрытый резервный батальон', 'резерв', 'Ленинград', '1942-02-01', NULL);
INSERT INTO game_hidden.military_unit VALUES (10004, 'Скрытая пустая рота', 'пехота', 'Москва', '1943-01-15', 74.5);
INSERT INTO game_hidden.military_unit VALUES (10005, 'Скрытый парный взвод (2 бойца)', 'разведка', 'Орёл', '1942-05-01', 81.0);
INSERT INTO game_hidden.military_unit VALUES (10006, 'Скрытый тройной взвод (3 бойца)', 'пехота', 'Курск', '1942-06-01', 83.0);
INSERT INTO game_hidden.military_unit VALUES (10007, 'Скрытый полк 500 бойцов', 'пехота', 'Сталинград', '1942-08-01', 86.0);
INSERT INTO game_hidden.military_unit VALUES (10008, 'Скрытый полк 501 боец', 'пехота', 'Берлин', '1945-04-01', 88.0);


--
-- Data for Name: soldier; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.soldier VALUES (1, 'Иванов Алексей Петрович', 1923, 'мужской', 'рядовой', 'пехота', 'Москва', 'жив', '1941-08-01', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (2, 'Смирнова Анна Васильевна', 1925, 'женский', 'старшина медицинской службы', 'медицинская служба', 'Ленинград', 'ранен', '1942-01-15', 'медсестра');
INSERT INTO game_hidden.soldier VALUES (3, 'Петров Дмитрий Иванович', 1918, 'мужской', 'сержант', 'артиллерия', 'Сталинград', 'убит', '1941-10-10', 'артиллерист');
INSERT INTO game_hidden.soldier VALUES (4, 'Козлов Николай Семёнович', 1920, 'мужской', 'лейтенант', 'танковые войска', 'Харьков', 'убит', '1941-09-10', 'танкист');
INSERT INTO game_hidden.soldier VALUES (5, 'Фёдорова Мария Ивановна', 1922, 'женский', 'ефрейтор', 'медицинская служба', 'Саратов', 'пропал без вести', '1942-01-20', 'санитар');
INSERT INTO game_hidden.soldier VALUES (6, 'Жуков Андрей Григорьевич', 1915, 'мужской', 'капитан', 'авиация', 'Минск', 'жив', '1941-06-22', 'лётчик');
INSERT INTO game_hidden.soldier VALUES (7, 'Павлов Яков Фёдорович', 1917, 'мужской', 'сержант', 'пехота', 'Сталинград', 'жив', '1942-09-01', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (8, 'Зайцева Людмила Михайловна', 1924, 'женский', 'младший сержант', 'пехота', 'Ленинград', 'ранен', '1943-01-15', 'снайпер');
INSERT INTO game_hidden.soldier VALUES (9, 'Громов Михаил Сергеевич', 1919, 'мужской', 'старшина', 'инженерные войска', 'Свердловск', 'жив', '1942-03-12', 'сапёр');
INSERT INTO game_hidden.soldier VALUES (10, 'Орлова Вера Павловна', 1921, 'женский', 'младший сержант', 'связисты', 'Куйбышев', 'ранен', '1943-07-01', 'радист');
INSERT INTO game_hidden.soldier VALUES (11, 'Новиков Александр Иванович', 1924, 'мужской', 'ефрейтор', 'кавалерия', 'Ростов-на-Дону', 'убит', '1944-08-20', 'кавалерист');
INSERT INTO game_hidden.soldier VALUES (12, 'Васнецова Татьяна Дмитриевна', 1923, 'женский', 'сержант', 'разведка', 'Смоленск', 'пропал без вести', '1943-11-02', 'разведчик');
INSERT INTO game_hidden.soldier VALUES (13, 'Кузнецов Пётр Васильевич', 1916, 'мужской', 'майор', 'НКВД', 'Мурманск', 'жив', '1941-10-01', 'командир подразделения');
INSERT INTO game_hidden.soldier VALUES (14, 'Белов Алексей Николаевич', 1925, 'мужской', 'рядовой', 'морская пехота', 'Севастополь', 'убит', '1941-10-15', 'морской пехотинец');
INSERT INTO game_hidden.soldier VALUES (15, 'Соколова Ольга Ивановна', 1920, 'женский', 'капитан медицинской службы', 'медицинская служба', 'Саратов', 'жив', '1942-06-15', 'хирург');
INSERT INTO game_hidden.soldier VALUES (16, 'Морозов Иван Кузьмич', 1914, 'мужской', 'полковник', 'артиллерия', 'Тула', 'жив', '1941-07-01', 'артиллерист');
INSERT INTO game_hidden.soldier VALUES (17, 'Волкова Елена Сергеевна', 1926, 'женский', 'ефрейтор', 'ПВО', 'Горький', 'ранен', '1943-09-15', 'зенитчик');
INSERT INTO game_hidden.soldier VALUES (18, 'Ткаченко Григорий Петрович', 1924, 'мужской', 'рядовой', 'пехота', 'Саратов', 'убит', '1942-09-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (19, 'Беляев Павел Дмитриевич', 1912, 'мужской', 'подполковник', 'кавалерия', 'Куйбышев', 'жив', '1941-08-30', 'кавалерист');
INSERT INTO game_hidden.soldier VALUES (20, 'Семёнова Валентина Михайловна', 1920, 'женский', 'ефрейтор', 'связисты', 'Омск', 'пропал без вести', '1942-11-11', 'связист');
INSERT INTO game_hidden.soldier VALUES (21, 'Ковалёв Сергей Николаевич', 1925, 'мужской', 'лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-02-01', 'танкист');
INSERT INTO game_hidden.soldier VALUES (22, 'Мельникова Галина Ивановна', 1924, 'женский', 'старший сержант', 'пехота', 'Сталинград', 'ранен', '1942-09-15', 'снайпер');
INSERT INTO game_hidden.soldier VALUES (23, 'Фёдоров Игорь Васильевич', 1913, 'мужской', 'полковник', 'авиация', 'Казань', 'убит', '1941-12-05', 'лётчик');
INSERT INTO game_hidden.soldier VALUES (24, 'Горбачёв Алексей Дмитриевич', 1926, 'мужской', 'рядовой', 'пехота', 'Воронеж', 'пропал без вести', '1943-07-22', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (25, 'Сидорова Екатерина Петровна', 1921, 'женский', 'сержант', 'связисты', 'Горький', 'жив', '1944-01-10', 'радист');
INSERT INTO game_hidden.soldier VALUES (26, 'Смирнов Василий Иванович', 1911, 'мужской', 'генерал-майор', 'артиллерия', 'Киев', 'убит', '1941-09-01', 'артиллерист');
INSERT INTO game_hidden.soldier VALUES (27, 'Крылова Надежда Фёдоровна', 1925, 'женский', 'рядовой', 'медицинская служба', 'Челябинск', 'жив', '1943-04-12', 'санитар');
INSERT INTO game_hidden.soldier VALUES (28, 'Орлов Денис Сергеевич', 1924, 'мужской', 'рядовой', 'пехота', 'Горький', 'пропал без вести', '1943-06-01', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (29, 'Жукова Елена Викторовна', 1923, 'женский', 'младший сержант', 'связисты', 'Горький', 'ранен', '1942-11-07', 'радист');
INSERT INTO game_hidden.soldier VALUES (30, 'Гришин Алексей Петрович', 1918, 'мужской', 'капитан', 'инженерные войска', 'Харьков', 'жив', '1941-07-01', 'инженер');
INSERT INTO game_hidden.soldier VALUES (31, 'Ткаченко Иван Григорьевич', 1920, 'мужской', 'старший сержант', 'танковые войска', 'Харьков', 'жив', '1941-08-15', 'танкист');
INSERT INTO game_hidden.soldier VALUES (32, 'Воронцова Лидия Павловна', 1924, 'женский', 'сержант', 'пехота', 'Ленинград', 'убит', '1943-01-20', 'снайпер');
INSERT INTO game_hidden.soldier VALUES (33, 'Жуковский Виктор Михайлович', 1915, 'мужской', 'полковник', 'артиллерия', 'Киев', 'пропал без вести', '1941-09-01', 'артиллерист');
INSERT INTO game_hidden.soldier VALUES (34, 'Морозова Анна Сергеевна', 1922, 'женский', 'ефрейтор', 'связисты', 'Ташкент', 'ранен', '1942-07-10', 'радист');
INSERT INTO game_hidden.soldier VALUES (35, 'Кузнецов Артём Игоревич', 1926, 'мужской', 'рядовой', 'пехота', 'Сталинград', 'жив', '1943-02-01', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (36, 'Соколовская Надежда Викторовна', 1923, 'женский', 'майор медицинской службы', 'медицинская служба', 'Москва', 'жив', '1941-10-15', 'хирург');
INSERT INTO game_hidden.soldier VALUES (37, 'Белов Дмитрий Николаевич', 1917, 'мужской', 'капитан', 'инженерные войска', 'Новосибирск', 'убит', '1942-05-20', 'инженер');
INSERT INTO game_hidden.soldier VALUES (38, 'Громова Екатерина Ивановна', 1925, 'женский', 'младший сержант', 'ПВО', 'Горький', 'жив', '1943-03-01', 'зенитчик');
INSERT INTO game_hidden.soldier VALUES (39, 'Фролов Павел Сергеевич', 1923, 'мужской', 'рядовой', 'морская пехота', 'Севастополь', 'пропал без вести', '1941-10-18', 'морской пехотинец');
INSERT INTO game_hidden.soldier VALUES (40, 'Ковалёва Ольга Дмитриевна', 1921, 'женский', 'сержант', 'разведка', 'Ташкент', 'ранен', '1942-09-05', 'разведчик');
INSERT INTO game_hidden.soldier VALUES (41, 'Иванова Светлана Николаевна', 1923, 'женский', 'младший лейтенант', 'авиация', 'Москва', 'жив', '1942-05-01', 'лётчик');
INSERT INTO game_hidden.soldier VALUES (42, 'Иванов Сергей Викторович', 1920, 'мужской', 'старший сержант', 'танковые войска', 'Свердловск', 'убит', '1942-01-10', 'танкист');
INSERT INTO game_hidden.soldier VALUES (43, 'Ивановский Виктор Олегович', 1921, 'мужской', 'лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-01-10', 'танкист');
INSERT INTO game_hidden.soldier VALUES (44, 'Литвяк Лидия Владимировна', 1921, 'женский', 'младший лейтенант', 'авиация', 'Москва', 'убит', '1942-05-22', 'лётчик');
INSERT INTO game_hidden.soldier VALUES (45, 'Буданова Екатерина Васильевна', 1916, 'женский', 'старший лейтенант', 'авиация', 'Саратов', 'ранен', '1942-05-22', 'лётчик');
INSERT INTO game_hidden.soldier VALUES (46, 'Никулина Евдокия Андреевна', 1917, 'женский', 'гвардии капитан', 'авиация', 'Куйбышев', 'жив', '1942-05-12', 'лётчик');
INSERT INTO game_hidden.soldier VALUES (47, 'Распопова Нина Максимовна', 1913, 'женский', 'лейтенант', 'авиация', 'Омск', 'ранен', '1942-05-12', 'лётчик');
INSERT INTO game_hidden.soldier VALUES (48, 'Сидоров Василий Павлович', 1919, 'мужской', 'рядовой', 'пехота', 'Горький', 'убит', '1942-08-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (49, 'Крылов Андрей Фёдорович', 1922, 'мужской', 'ефрейтор', 'инженерные войска', 'Тула', 'ранен', '1942-08-02', 'сапёр');
INSERT INTO game_hidden.soldier VALUES (50, 'Захаров Илья Константинович', 1921, 'мужской', 'младший сержант', 'пехота', 'Саратов', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (51, 'Борисов Фёдор Петрович', 1919, 'мужской', 'старшина', 'морская пехота', 'Сталинград', 'убит', '1941-10-12', 'морской пехотинец');
INSERT INTO game_hidden.soldier VALUES (52, 'Сорокин Владимир Иванович', 1921, 'мужской', 'старший лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-01-22', 'танкист');
INSERT INTO game_hidden.soldier VALUES (53, 'Михайлов Олег Сергеевич', 1922, 'мужской', 'сержант', 'танковые войска', 'Свердловск', 'ранен', '1943-01-22', 'механик-водитель');
INSERT INTO game_hidden.soldier VALUES (54, 'Егоров Павел Николаевич', 1920, 'мужской', 'сержант', 'морская пехота', 'Краснодар', 'жив', '1943-04-16', 'морской пехотинец');
INSERT INTO game_hidden.soldier VALUES (55, 'Денисов Максим Игоревич', 1923, 'мужской', 'рядовой', 'пехота', 'Москва', 'жив', '1943-03-14', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (56, 'Алексеева Наталья Петровна', 1924, 'женский', 'младший сержант', 'пехота', 'Ленинград', 'жив', '1943-03-18', 'снайпер');
INSERT INTO game_hidden.soldier VALUES (57, 'Комаров Дмитрий Алексеевич', 1918, 'мужской', 'капитан', 'авиация', 'Казань', 'жив', '1942-08-05', 'лётчик');
INSERT INTO game_hidden.soldier VALUES (58, 'Фомин Виктор Степанович', 1920, 'мужской', 'лейтенант', 'авиация', 'Куйбышев', 'ранен', '1942-08-10', 'штурман');
INSERT INTO game_hidden.soldier VALUES (59, 'Гусев Николай Васильевич', 1919, 'мужской', 'сержант', 'пехота', 'Ленинград', 'жив', '1941-09-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (60, 'Попов Игорь Дмитриевич', 1921, 'мужской', 'старший лейтенант', 'пехота', 'Сталинград', 'жив', '1943-04-15', 'командир роты');
INSERT INTO game_hidden.soldier VALUES (61, 'Тихонова Анна Григорьевна', 1923, 'женский', 'рядовой', 'медицинская служба', 'Воронеж', 'жив', '1943-04-20', 'санитар');
INSERT INTO game_hidden.soldier VALUES (62, 'Романов Алексей Семёнович', 1922, 'мужской', 'сержант', 'пехота', 'Омск', 'жив', '1944-01-12', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (63, 'Киселёва Вера Николаевна', 1924, 'женский', 'ефрейтор', 'медицинская служба', 'Саратов', 'жив', '1942-09-02', 'медсестра');
INSERT INTO game_hidden.soldier VALUES (64, 'Медведева Ирина Павловна', 1923, 'женский', 'старшина', 'медицинская служба', 'Казань', 'жив', '1942-09-05', 'санинструктор');
INSERT INTO game_hidden.soldier VALUES (65, 'Карпов Степан Ильич', 1920, 'мужской', 'сержант', 'разведка', 'Свердловск', 'убит', '1941-12-05', 'разведчик');
INSERT INTO game_hidden.soldier VALUES (66, 'Лебедев Константин Петрович', 1919, 'мужской', 'лейтенант', 'НКВД', 'Москва', 'жив', '1941-07-01', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (67, 'Марков Евгений Андреевич', 1921, 'мужской', 'ефрейтор', 'пехота', 'Курск', 'жив', '1943-06-05', 'вожатый-кинолог');
INSERT INTO game_hidden.soldier VALUES (68, 'Куликов Сергей Иванович', 1919, 'мужской', 'старший сержант', 'артиллерия', 'Сталинград', 'жив', '1942-09-02', 'артиллерист');
INSERT INTO game_hidden.soldier VALUES (69, 'Савельев Роман Олегович', 1922, 'мужской', 'рядовой', 'инженерные войска', 'Горький', 'жив', '1943-05-15', 'сапёр');
INSERT INTO game_hidden.soldier VALUES (70, 'Давыдов Юрий Михайлович', 1923, 'мужской', 'младший сержант', 'пехота', 'Новосибирск', 'жив', '1942-02-05', 'инструктор');
INSERT INTO game_hidden.soldier VALUES (71, 'Антонов Глеб Викторович', 1921, 'мужской', 'сержант', 'инженерные войска', 'Челябинск', 'жив', '1943-04-22', 'сапёр');
INSERT INTO game_hidden.soldier VALUES (72, 'Власов Артём Сергеевич', 1924, 'мужской', 'рядовой', 'пехота', 'Саратов', 'жив', '1942-03-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (73, 'Ершова Мария Алексеевна', 1923, 'женский', 'ефрейтор', 'связисты', 'Саратов', 'жив', '1942-03-10', 'связист');
INSERT INTO game_hidden.soldier VALUES (10001, 'Иванов Пётр Скрытый', 1925, 'мужской', 'рядовой', 'пехота', 'Архангельск', 'жив', '1942-05-10', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10002, 'Соколова Нина Скрытая', 1924, 'женский', 'ефрейтор', 'разведка', 'Архангельск', 'жив', '1942-05-12', 'разведчик');
INSERT INTO game_hidden.soldier VALUES (10003, 'Громов Андрей Скрытый', 1917, 'мужской', 'сержант', 'пехота', 'Молотов', 'жив', '1942-06-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10004, 'Воронова Ольга Скрытая', 1910, 'женский', 'старшина', 'пехота', 'Молотов', 'жив', '1942-06-06', 'снайпер');
INSERT INTO game_hidden.soldier VALUES (10005, 'Степанов Виктор Скрытый', 1920, 'мужской', 'лейтенант', 'пехота', 'Москва', 'убит', '1942-06-10', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10006, 'Титов Николай Скрытый', 1919, 'мужской', 'сержант', 'пехота', 'Курск', 'убит', '1941-06-25', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10007, 'Крылова Елена Скрытая', 1922, 'женский', 'старший сержант', 'танковые войска', 'Сталинград', 'ранен', '1942-07-05', 'радист');
INSERT INTO game_hidden.soldier VALUES (10008, 'Морозов Олег Скрытый', 1921, 'мужской', 'рядовой', 'пехота', 'Ленинград', 'пропал без вести', '1942-02-10', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10153, 'Боец-500-53', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10009, 'Федотов Илья Скрытый', 1920, 'мужской', 'лейтенант', 'танковые войска', 'Сталинград', 'жив', '1942-07-05', 'танкист');
INSERT INTO game_hidden.soldier VALUES (10010, 'Орлова Анна Скрытая', 1922, 'женский', 'младший сержант', 'медицинская служба', 'Саратов', 'жив', '1942-07-10', 'медсестра');
INSERT INTO game_hidden.soldier VALUES (10101, 'Боец-500-1', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10102, 'Боец-500-2', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10103, 'Боец-500-3', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10104, 'Боец-500-4', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10105, 'Боец-500-5', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10106, 'Боец-500-6', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10107, 'Боец-500-7', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10108, 'Боец-500-8', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10109, 'Боец-500-9', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10110, 'Боец-500-10', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10111, 'Боец-500-11', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10112, 'Боец-500-12', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10113, 'Боец-500-13', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10114, 'Боец-500-14', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10115, 'Боец-500-15', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10116, 'Боец-500-16', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10117, 'Боец-500-17', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10118, 'Боец-500-18', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10119, 'Боец-500-19', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10120, 'Боец-500-20', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10121, 'Боец-500-21', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10122, 'Боец-500-22', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10123, 'Боец-500-23', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10124, 'Боец-500-24', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10125, 'Боец-500-25', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10126, 'Боец-500-26', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10127, 'Боец-500-27', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10128, 'Боец-500-28', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10129, 'Боец-500-29', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10130, 'Боец-500-30', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10131, 'Боец-500-31', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10132, 'Боец-500-32', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10133, 'Боец-500-33', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10134, 'Боец-500-34', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10135, 'Боец-500-35', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10136, 'Боец-500-36', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10137, 'Боец-500-37', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10138, 'Боец-500-38', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10139, 'Боец-500-39', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10140, 'Боец-500-40', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10141, 'Боец-500-41', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10142, 'Боец-500-42', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10143, 'Боец-500-43', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10144, 'Боец-500-44', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10145, 'Боец-500-45', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10146, 'Боец-500-46', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10147, 'Боец-500-47', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10148, 'Боец-500-48', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10149, 'Боец-500-49', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10150, 'Боец-500-50', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10151, 'Боец-500-51', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10152, 'Боец-500-52', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10154, 'Боец-500-54', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10155, 'Боец-500-55', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10156, 'Боец-500-56', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10157, 'Боец-500-57', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10158, 'Боец-500-58', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10159, 'Боец-500-59', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10160, 'Боец-500-60', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10161, 'Боец-500-61', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10162, 'Боец-500-62', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10163, 'Боец-500-63', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10164, 'Боец-500-64', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10165, 'Боец-500-65', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10166, 'Боец-500-66', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10167, 'Боец-500-67', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10168, 'Боец-500-68', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10169, 'Боец-500-69', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10170, 'Боец-500-70', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10171, 'Боец-500-71', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10172, 'Боец-500-72', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10173, 'Боец-500-73', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10174, 'Боец-500-74', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10175, 'Боец-500-75', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10176, 'Боец-500-76', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10177, 'Боец-500-77', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10178, 'Боец-500-78', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10179, 'Боец-500-79', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10180, 'Боец-500-80', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10181, 'Боец-500-81', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10182, 'Боец-500-82', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10183, 'Боец-500-83', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10184, 'Боец-500-84', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10185, 'Боец-500-85', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10186, 'Боец-500-86', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10187, 'Боец-500-87', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10188, 'Боец-500-88', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10189, 'Боец-500-89', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10190, 'Боец-500-90', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10191, 'Боец-500-91', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10192, 'Боец-500-92', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10193, 'Боец-500-93', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10194, 'Боец-500-94', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10195, 'Боец-500-95', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10196, 'Боец-500-96', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10197, 'Боец-500-97', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10198, 'Боец-500-98', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10199, 'Боец-500-99', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10200, 'Боец-500-100', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10201, 'Боец-500-101', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10202, 'Боец-500-102', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10203, 'Боец-500-103', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10204, 'Боец-500-104', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10205, 'Боец-500-105', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10206, 'Боец-500-106', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10207, 'Боец-500-107', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10208, 'Боец-500-108', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10209, 'Боец-500-109', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10210, 'Боец-500-110', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10211, 'Боец-500-111', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10212, 'Боец-500-112', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10213, 'Боец-500-113', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10214, 'Боец-500-114', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10215, 'Боец-500-115', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10216, 'Боец-500-116', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10217, 'Боец-500-117', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10218, 'Боец-500-118', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10219, 'Боец-500-119', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10220, 'Боец-500-120', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10221, 'Боец-500-121', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10222, 'Боец-500-122', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10223, 'Боец-500-123', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10224, 'Боец-500-124', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10225, 'Боец-500-125', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10226, 'Боец-500-126', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10227, 'Боец-500-127', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10228, 'Боец-500-128', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10229, 'Боец-500-129', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10230, 'Боец-500-130', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10231, 'Боец-500-131', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10232, 'Боец-500-132', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10233, 'Боец-500-133', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10234, 'Боец-500-134', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10235, 'Боец-500-135', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10236, 'Боец-500-136', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10237, 'Боец-500-137', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10238, 'Боец-500-138', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10239, 'Боец-500-139', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10240, 'Боец-500-140', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10241, 'Боец-500-141', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10242, 'Боец-500-142', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10243, 'Боец-500-143', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10244, 'Боец-500-144', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10245, 'Боец-500-145', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10246, 'Боец-500-146', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10247, 'Боец-500-147', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10248, 'Боец-500-148', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10249, 'Боец-500-149', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10250, 'Боец-500-150', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10251, 'Боец-500-151', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10252, 'Боец-500-152', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10253, 'Боец-500-153', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10254, 'Боец-500-154', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10255, 'Боец-500-155', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10256, 'Боец-500-156', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10257, 'Боец-500-157', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10258, 'Боец-500-158', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10259, 'Боец-500-159', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10260, 'Боец-500-160', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10261, 'Боец-500-161', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10262, 'Боец-500-162', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10263, 'Боец-500-163', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10264, 'Боец-500-164', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10265, 'Боец-500-165', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10266, 'Боец-500-166', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10267, 'Боец-500-167', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10268, 'Боец-500-168', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10269, 'Боец-500-169', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10270, 'Боец-500-170', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10271, 'Боец-500-171', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10272, 'Боец-500-172', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10273, 'Боец-500-173', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10274, 'Боец-500-174', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10275, 'Боец-500-175', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10276, 'Боец-500-176', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10277, 'Боец-500-177', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10278, 'Боец-500-178', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10279, 'Боец-500-179', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10280, 'Боец-500-180', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10281, 'Боец-500-181', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10282, 'Боец-500-182', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10283, 'Боец-500-183', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10284, 'Боец-500-184', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10285, 'Боец-500-185', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10286, 'Боец-500-186', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10287, 'Боец-500-187', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10288, 'Боец-500-188', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10289, 'Боец-500-189', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10290, 'Боец-500-190', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10291, 'Боец-500-191', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10292, 'Боец-500-192', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10293, 'Боец-500-193', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10294, 'Боец-500-194', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10295, 'Боец-500-195', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10296, 'Боец-500-196', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10297, 'Боец-500-197', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10298, 'Боец-500-198', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10299, 'Боец-500-199', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10300, 'Боец-500-200', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10301, 'Боец-500-201', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10302, 'Боец-500-202', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10303, 'Боец-500-203', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10304, 'Боец-500-204', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10305, 'Боец-500-205', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10306, 'Боец-500-206', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10307, 'Боец-500-207', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10308, 'Боец-500-208', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10309, 'Боец-500-209', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10310, 'Боец-500-210', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10311, 'Боец-500-211', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10312, 'Боец-500-212', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10313, 'Боец-500-213', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10314, 'Боец-500-214', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10315, 'Боец-500-215', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10316, 'Боец-500-216', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10317, 'Боец-500-217', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10318, 'Боец-500-218', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10319, 'Боец-500-219', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10320, 'Боец-500-220', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10321, 'Боец-500-221', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10322, 'Боец-500-222', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10323, 'Боец-500-223', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10324, 'Боец-500-224', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10325, 'Боец-500-225', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10326, 'Боец-500-226', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10327, 'Боец-500-227', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10328, 'Боец-500-228', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10329, 'Боец-500-229', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10330, 'Боец-500-230', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10331, 'Боец-500-231', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10332, 'Боец-500-232', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10333, 'Боец-500-233', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10334, 'Боец-500-234', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10335, 'Боец-500-235', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10336, 'Боец-500-236', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10337, 'Боец-500-237', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10338, 'Боец-500-238', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10339, 'Боец-500-239', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10340, 'Боец-500-240', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10341, 'Боец-500-241', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10342, 'Боец-500-242', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10343, 'Боец-500-243', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10344, 'Боец-500-244', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10345, 'Боец-500-245', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10346, 'Боец-500-246', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10347, 'Боец-500-247', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10348, 'Боец-500-248', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10349, 'Боец-500-249', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10350, 'Боец-500-250', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10351, 'Боец-500-251', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10352, 'Боец-500-252', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10353, 'Боец-500-253', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10354, 'Боец-500-254', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10355, 'Боец-500-255', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10356, 'Боец-500-256', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10357, 'Боец-500-257', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10358, 'Боец-500-258', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10359, 'Боец-500-259', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10360, 'Боец-500-260', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10361, 'Боец-500-261', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10362, 'Боец-500-262', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10363, 'Боец-500-263', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10364, 'Боец-500-264', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10365, 'Боец-500-265', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10366, 'Боец-500-266', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10367, 'Боец-500-267', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10368, 'Боец-500-268', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10369, 'Боец-500-269', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10370, 'Боец-500-270', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10371, 'Боец-500-271', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10372, 'Боец-500-272', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10373, 'Боец-500-273', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10374, 'Боец-500-274', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10375, 'Боец-500-275', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10376, 'Боец-500-276', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10377, 'Боец-500-277', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10378, 'Боец-500-278', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10379, 'Боец-500-279', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10380, 'Боец-500-280', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10381, 'Боец-500-281', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10382, 'Боец-500-282', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10383, 'Боец-500-283', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10384, 'Боец-500-284', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10385, 'Боец-500-285', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10386, 'Боец-500-286', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10387, 'Боец-500-287', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10388, 'Боец-500-288', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10389, 'Боец-500-289', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10390, 'Боец-500-290', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10391, 'Боец-500-291', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10392, 'Боец-500-292', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10393, 'Боец-500-293', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10394, 'Боец-500-294', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10395, 'Боец-500-295', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10396, 'Боец-500-296', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10397, 'Боец-500-297', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10398, 'Боец-500-298', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10399, 'Боец-500-299', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10400, 'Боец-500-300', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10401, 'Боец-500-301', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10402, 'Боец-500-302', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10403, 'Боец-500-303', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10404, 'Боец-500-304', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10405, 'Боец-500-305', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10406, 'Боец-500-306', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10407, 'Боец-500-307', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10408, 'Боец-500-308', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10409, 'Боец-500-309', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10410, 'Боец-500-310', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10411, 'Боец-500-311', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10412, 'Боец-500-312', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10413, 'Боец-500-313', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10414, 'Боец-500-314', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10415, 'Боец-500-315', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10416, 'Боец-500-316', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10417, 'Боец-500-317', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10418, 'Боец-500-318', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10419, 'Боец-500-319', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10420, 'Боец-500-320', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10421, 'Боец-500-321', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10422, 'Боец-500-322', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10423, 'Боец-500-323', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10424, 'Боец-500-324', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10425, 'Боец-500-325', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10426, 'Боец-500-326', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10427, 'Боец-500-327', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10428, 'Боец-500-328', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10429, 'Боец-500-329', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10430, 'Боец-500-330', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10431, 'Боец-500-331', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10432, 'Боец-500-332', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10433, 'Боец-500-333', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10434, 'Боец-500-334', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10435, 'Боец-500-335', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10436, 'Боец-500-336', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10437, 'Боец-500-337', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10438, 'Боец-500-338', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10439, 'Боец-500-339', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10440, 'Боец-500-340', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10441, 'Боец-500-341', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10442, 'Боец-500-342', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10443, 'Боец-500-343', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10444, 'Боец-500-344', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10445, 'Боец-500-345', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10446, 'Боец-500-346', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10447, 'Боец-500-347', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10448, 'Боец-500-348', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10449, 'Боец-500-349', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10450, 'Боец-500-350', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10451, 'Боец-500-351', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10452, 'Боец-500-352', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10453, 'Боец-500-353', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10454, 'Боец-500-354', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10455, 'Боец-500-355', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10456, 'Боец-500-356', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10457, 'Боец-500-357', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10458, 'Боец-500-358', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10459, 'Боец-500-359', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10460, 'Боец-500-360', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10461, 'Боец-500-361', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10462, 'Боец-500-362', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10463, 'Боец-500-363', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10464, 'Боец-500-364', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10465, 'Боец-500-365', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10466, 'Боец-500-366', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10467, 'Боец-500-367', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10468, 'Боец-500-368', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10469, 'Боец-500-369', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10470, 'Боец-500-370', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10471, 'Боец-500-371', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10472, 'Боец-500-372', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10473, 'Боец-500-373', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10474, 'Боец-500-374', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10475, 'Боец-500-375', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10476, 'Боец-500-376', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10477, 'Боец-500-377', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10478, 'Боец-500-378', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10479, 'Боец-500-379', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10480, 'Боец-500-380', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10481, 'Боец-500-381', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10482, 'Боец-500-382', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10483, 'Боец-500-383', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10484, 'Боец-500-384', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10485, 'Боец-500-385', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10486, 'Боец-500-386', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10487, 'Боец-500-387', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10488, 'Боец-500-388', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10489, 'Боец-500-389', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10490, 'Боец-500-390', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10491, 'Боец-500-391', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10492, 'Боец-500-392', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10493, 'Боец-500-393', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10494, 'Боец-500-394', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10495, 'Боец-500-395', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10496, 'Боец-500-396', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10497, 'Боец-500-397', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10498, 'Боец-500-398', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10499, 'Боец-500-399', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10500, 'Боец-500-400', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10501, 'Боец-500-401', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10502, 'Боец-500-402', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10503, 'Боец-500-403', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10504, 'Боец-500-404', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10505, 'Боец-500-405', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10506, 'Боец-500-406', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10507, 'Боец-500-407', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10508, 'Боец-500-408', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10509, 'Боец-500-409', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10510, 'Боец-500-410', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10511, 'Боец-500-411', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10512, 'Боец-500-412', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10513, 'Боец-500-413', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10514, 'Боец-500-414', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10515, 'Боец-500-415', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10516, 'Боец-500-416', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10517, 'Боец-500-417', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10518, 'Боец-500-418', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10519, 'Боец-500-419', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10520, 'Боец-500-420', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10521, 'Боец-500-421', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10522, 'Боец-500-422', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10523, 'Боец-500-423', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10524, 'Боец-500-424', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10525, 'Боец-500-425', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10526, 'Боец-500-426', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10527, 'Боец-500-427', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10528, 'Боец-500-428', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10529, 'Боец-500-429', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10530, 'Боец-500-430', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10531, 'Боец-500-431', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10532, 'Боец-500-432', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10533, 'Боец-500-433', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10534, 'Боец-500-434', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10535, 'Боец-500-435', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10536, 'Боец-500-436', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10537, 'Боец-500-437', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10538, 'Боец-500-438', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10539, 'Боец-500-439', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10540, 'Боец-500-440', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10541, 'Боец-500-441', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10542, 'Боец-500-442', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10543, 'Боец-500-443', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10544, 'Боец-500-444', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10545, 'Боец-500-445', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10546, 'Боец-500-446', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10547, 'Боец-500-447', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10548, 'Боец-500-448', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10549, 'Боец-500-449', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10550, 'Боец-500-450', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10551, 'Боец-500-451', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10552, 'Боец-500-452', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10553, 'Боец-500-453', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10554, 'Боец-500-454', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10555, 'Боец-500-455', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10556, 'Боец-500-456', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10557, 'Боец-500-457', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10558, 'Боец-500-458', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10559, 'Боец-500-459', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10560, 'Боец-500-460', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10561, 'Боец-500-461', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10562, 'Боец-500-462', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10563, 'Боец-500-463', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10564, 'Боец-500-464', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10565, 'Боец-500-465', 1919, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10566, 'Боец-500-466', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10567, 'Боец-500-467', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10568, 'Боец-500-468', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10569, 'Боец-500-469', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10570, 'Боец-500-470', 1924, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10571, 'Боец-500-471', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10572, 'Боец-500-472', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10573, 'Боец-500-473', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10574, 'Боец-500-474', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10575, 'Боец-500-475', 1921, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10576, 'Боец-500-476', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10577, 'Боец-500-477', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10578, 'Боец-500-478', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10579, 'Боец-500-479', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10580, 'Боец-500-480', 1918, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10581, 'Боец-500-481', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10582, 'Боец-500-482', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10583, 'Боец-500-483', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10584, 'Боец-500-484', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10585, 'Боец-500-485', 1923, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10586, 'Боец-500-486', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10587, 'Боец-500-487', 1925, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10588, 'Боец-500-488', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10589, 'Боец-500-489', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10590, 'Боец-500-490', 1920, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10591, 'Боец-500-491', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10592, 'Боец-500-492', 1922, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10593, 'Боец-500-493', 1923, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10594, 'Боец-500-494', 1924, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10595, 'Боец-500-495', 1925, 'женский', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10596, 'Боец-500-496', 1918, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10597, 'Боец-500-497', 1919, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10598, 'Боец-500-498', 1920, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10599, 'Боец-500-499', 1921, 'мужской', 'рядовой', 'пехота', 'Свердловск', 'жив', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (10600, 'Боец-500-500', 1922, 'женский', 'рядовой', 'пехота', 'Свердловск', 'ранен', '1942-08-05', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11001, 'Боец-501-1', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11002, 'Боец-501-2', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11003, 'Боец-501-3', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11004, 'Боец-501-4', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11005, 'Боец-501-5', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11006, 'Боец-501-6', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11007, 'Боец-501-7', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11008, 'Боец-501-8', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11009, 'Боец-501-9', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11010, 'Боец-501-10', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11011, 'Боец-501-11', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11012, 'Боец-501-12', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11013, 'Боец-501-13', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11014, 'Боец-501-14', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11015, 'Боец-501-15', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11016, 'Боец-501-16', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11017, 'Боец-501-17', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11018, 'Боец-501-18', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11019, 'Боец-501-19', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11020, 'Боец-501-20', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11021, 'Боец-501-21', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11022, 'Боец-501-22', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11023, 'Боец-501-23', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11024, 'Боец-501-24', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11025, 'Боец-501-25', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11026, 'Боец-501-26', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11027, 'Боец-501-27', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11028, 'Боец-501-28', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11029, 'Боец-501-29', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11030, 'Боец-501-30', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11031, 'Боец-501-31', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11032, 'Боец-501-32', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11033, 'Боец-501-33', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11034, 'Боец-501-34', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11035, 'Боец-501-35', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11036, 'Боец-501-36', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11037, 'Боец-501-37', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11038, 'Боец-501-38', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11039, 'Боец-501-39', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11040, 'Боец-501-40', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11041, 'Боец-501-41', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11042, 'Боец-501-42', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11043, 'Боец-501-43', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11044, 'Боец-501-44', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11045, 'Боец-501-45', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11046, 'Боец-501-46', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11047, 'Боец-501-47', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11048, 'Боец-501-48', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11049, 'Боец-501-49', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11050, 'Боец-501-50', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11051, 'Боец-501-51', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11052, 'Боец-501-52', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11053, 'Боец-501-53', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11054, 'Боец-501-54', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11055, 'Боец-501-55', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11056, 'Боец-501-56', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11057, 'Боец-501-57', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11058, 'Боец-501-58', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11059, 'Боец-501-59', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11060, 'Боец-501-60', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11061, 'Боец-501-61', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11062, 'Боец-501-62', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11063, 'Боец-501-63', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11064, 'Боец-501-64', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11065, 'Боец-501-65', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11066, 'Боец-501-66', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11067, 'Боец-501-67', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11068, 'Боец-501-68', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11069, 'Боец-501-69', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11070, 'Боец-501-70', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11071, 'Боец-501-71', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11072, 'Боец-501-72', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11073, 'Боец-501-73', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11074, 'Боец-501-74', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11075, 'Боец-501-75', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11076, 'Боец-501-76', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11077, 'Боец-501-77', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11078, 'Боец-501-78', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11079, 'Боец-501-79', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11080, 'Боец-501-80', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11081, 'Боец-501-81', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11082, 'Боец-501-82', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11083, 'Боец-501-83', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11084, 'Боец-501-84', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11085, 'Боец-501-85', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11086, 'Боец-501-86', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11087, 'Боец-501-87', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11088, 'Боец-501-88', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11089, 'Боец-501-89', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11090, 'Боец-501-90', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11091, 'Боец-501-91', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11092, 'Боец-501-92', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11093, 'Боец-501-93', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11094, 'Боец-501-94', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11095, 'Боец-501-95', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11096, 'Боец-501-96', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11097, 'Боец-501-97', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11098, 'Боец-501-98', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11099, 'Боец-501-99', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11100, 'Боец-501-100', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11101, 'Боец-501-101', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11102, 'Боец-501-102', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11103, 'Боец-501-103', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11104, 'Боец-501-104', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11105, 'Боец-501-105', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11106, 'Боец-501-106', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11107, 'Боец-501-107', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11108, 'Боец-501-108', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11109, 'Боец-501-109', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11110, 'Боец-501-110', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11111, 'Боец-501-111', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11112, 'Боец-501-112', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11113, 'Боец-501-113', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11114, 'Боец-501-114', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11115, 'Боец-501-115', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11116, 'Боец-501-116', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11117, 'Боец-501-117', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11118, 'Боец-501-118', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11119, 'Боец-501-119', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11120, 'Боец-501-120', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11121, 'Боец-501-121', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11122, 'Боец-501-122', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11123, 'Боец-501-123', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11124, 'Боец-501-124', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11125, 'Боец-501-125', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11126, 'Боец-501-126', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11127, 'Боец-501-127', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11128, 'Боец-501-128', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11129, 'Боец-501-129', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11130, 'Боец-501-130', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11131, 'Боец-501-131', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11132, 'Боец-501-132', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11133, 'Боец-501-133', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11134, 'Боец-501-134', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11135, 'Боец-501-135', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11136, 'Боец-501-136', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11137, 'Боец-501-137', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11138, 'Боец-501-138', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11139, 'Боец-501-139', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11140, 'Боец-501-140', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11141, 'Боец-501-141', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11142, 'Боец-501-142', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11143, 'Боец-501-143', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11144, 'Боец-501-144', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11145, 'Боец-501-145', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11146, 'Боец-501-146', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11147, 'Боец-501-147', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11148, 'Боец-501-148', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11149, 'Боец-501-149', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11150, 'Боец-501-150', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11151, 'Боец-501-151', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11152, 'Боец-501-152', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11153, 'Боец-501-153', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11154, 'Боец-501-154', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11155, 'Боец-501-155', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11156, 'Боец-501-156', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11157, 'Боец-501-157', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11158, 'Боец-501-158', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11159, 'Боец-501-159', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11160, 'Боец-501-160', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11161, 'Боец-501-161', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11162, 'Боец-501-162', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11163, 'Боец-501-163', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11164, 'Боец-501-164', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11165, 'Боец-501-165', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11166, 'Боец-501-166', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11167, 'Боец-501-167', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11168, 'Боец-501-168', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11169, 'Боец-501-169', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11170, 'Боец-501-170', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11171, 'Боец-501-171', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11172, 'Боец-501-172', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11173, 'Боец-501-173', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11174, 'Боец-501-174', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11175, 'Боец-501-175', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11176, 'Боец-501-176', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11177, 'Боец-501-177', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11178, 'Боец-501-178', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11179, 'Боец-501-179', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11180, 'Боец-501-180', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11181, 'Боец-501-181', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11182, 'Боец-501-182', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11183, 'Боец-501-183', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11184, 'Боец-501-184', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11185, 'Боец-501-185', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11186, 'Боец-501-186', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11187, 'Боец-501-187', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11188, 'Боец-501-188', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11189, 'Боец-501-189', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11190, 'Боец-501-190', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11191, 'Боец-501-191', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11192, 'Боец-501-192', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11193, 'Боец-501-193', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11194, 'Боец-501-194', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11195, 'Боец-501-195', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11196, 'Боец-501-196', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11197, 'Боец-501-197', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11198, 'Боец-501-198', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11199, 'Боец-501-199', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11200, 'Боец-501-200', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11201, 'Боец-501-201', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11202, 'Боец-501-202', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11203, 'Боец-501-203', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11204, 'Боец-501-204', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11205, 'Боец-501-205', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11206, 'Боец-501-206', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11207, 'Боец-501-207', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11208, 'Боец-501-208', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11209, 'Боец-501-209', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11210, 'Боец-501-210', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11211, 'Боец-501-211', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11212, 'Боец-501-212', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11213, 'Боец-501-213', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11214, 'Боец-501-214', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11215, 'Боец-501-215', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11216, 'Боец-501-216', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11217, 'Боец-501-217', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11218, 'Боец-501-218', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11219, 'Боец-501-219', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11220, 'Боец-501-220', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11221, 'Боец-501-221', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11222, 'Боец-501-222', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11223, 'Боец-501-223', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11224, 'Боец-501-224', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11225, 'Боец-501-225', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11226, 'Боец-501-226', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11227, 'Боец-501-227', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11228, 'Боец-501-228', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11229, 'Боец-501-229', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11230, 'Боец-501-230', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11231, 'Боец-501-231', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11232, 'Боец-501-232', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11233, 'Боец-501-233', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11234, 'Боец-501-234', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11235, 'Боец-501-235', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11236, 'Боец-501-236', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11237, 'Боец-501-237', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11238, 'Боец-501-238', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11239, 'Боец-501-239', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11240, 'Боец-501-240', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11241, 'Боец-501-241', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11242, 'Боец-501-242', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11243, 'Боец-501-243', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11244, 'Боец-501-244', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11245, 'Боец-501-245', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11246, 'Боец-501-246', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11247, 'Боец-501-247', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11248, 'Боец-501-248', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11249, 'Боец-501-249', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11250, 'Боец-501-250', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11251, 'Боец-501-251', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11252, 'Боец-501-252', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11253, 'Боец-501-253', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11254, 'Боец-501-254', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11255, 'Боец-501-255', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11256, 'Боец-501-256', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11257, 'Боец-501-257', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11258, 'Боец-501-258', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11259, 'Боец-501-259', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11260, 'Боец-501-260', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11261, 'Боец-501-261', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11262, 'Боец-501-262', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11263, 'Боец-501-263', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11264, 'Боец-501-264', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11265, 'Боец-501-265', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11266, 'Боец-501-266', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11267, 'Боец-501-267', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11268, 'Боец-501-268', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11269, 'Боец-501-269', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11270, 'Боец-501-270', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11271, 'Боец-501-271', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11272, 'Боец-501-272', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11273, 'Боец-501-273', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11274, 'Боец-501-274', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11275, 'Боец-501-275', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11276, 'Боец-501-276', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11277, 'Боец-501-277', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11278, 'Боец-501-278', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11279, 'Боец-501-279', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11280, 'Боец-501-280', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11281, 'Боец-501-281', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11282, 'Боец-501-282', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11283, 'Боец-501-283', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11284, 'Боец-501-284', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11285, 'Боец-501-285', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11286, 'Боец-501-286', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11287, 'Боец-501-287', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11288, 'Боец-501-288', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11289, 'Боец-501-289', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11290, 'Боец-501-290', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11291, 'Боец-501-291', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11292, 'Боец-501-292', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11293, 'Боец-501-293', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11294, 'Боец-501-294', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11295, 'Боец-501-295', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11296, 'Боец-501-296', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11297, 'Боец-501-297', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11298, 'Боец-501-298', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11299, 'Боец-501-299', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11300, 'Боец-501-300', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11301, 'Боец-501-301', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11302, 'Боец-501-302', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11303, 'Боец-501-303', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11304, 'Боец-501-304', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11305, 'Боец-501-305', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11306, 'Боец-501-306', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11307, 'Боец-501-307', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11308, 'Боец-501-308', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11309, 'Боец-501-309', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11310, 'Боец-501-310', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11311, 'Боец-501-311', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11312, 'Боец-501-312', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11313, 'Боец-501-313', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11314, 'Боец-501-314', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11315, 'Боец-501-315', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11316, 'Боец-501-316', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11317, 'Боец-501-317', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11318, 'Боец-501-318', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11319, 'Боец-501-319', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11320, 'Боец-501-320', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11321, 'Боец-501-321', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11322, 'Боец-501-322', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11323, 'Боец-501-323', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11324, 'Боец-501-324', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11325, 'Боец-501-325', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11326, 'Боец-501-326', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11327, 'Боец-501-327', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11328, 'Боец-501-328', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11329, 'Боец-501-329', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11330, 'Боец-501-330', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11331, 'Боец-501-331', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11332, 'Боец-501-332', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11333, 'Боец-501-333', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11334, 'Боец-501-334', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11335, 'Боец-501-335', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11336, 'Боец-501-336', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11337, 'Боец-501-337', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11338, 'Боец-501-338', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11339, 'Боец-501-339', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11340, 'Боец-501-340', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11341, 'Боец-501-341', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11342, 'Боец-501-342', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11343, 'Боец-501-343', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11344, 'Боец-501-344', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11345, 'Боец-501-345', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11346, 'Боец-501-346', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11347, 'Боец-501-347', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11348, 'Боец-501-348', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11349, 'Боец-501-349', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11350, 'Боец-501-350', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11351, 'Боец-501-351', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11352, 'Боец-501-352', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11353, 'Боец-501-353', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11354, 'Боец-501-354', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11355, 'Боец-501-355', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11356, 'Боец-501-356', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11357, 'Боец-501-357', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11358, 'Боец-501-358', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11359, 'Боец-501-359', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11360, 'Боец-501-360', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11361, 'Боец-501-361', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11362, 'Боец-501-362', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11363, 'Боец-501-363', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11364, 'Боец-501-364', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11365, 'Боец-501-365', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11366, 'Боец-501-366', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11367, 'Боец-501-367', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11368, 'Боец-501-368', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11369, 'Боец-501-369', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11370, 'Боец-501-370', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11371, 'Боец-501-371', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11372, 'Боец-501-372', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11373, 'Боец-501-373', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11374, 'Боец-501-374', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11375, 'Боец-501-375', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11376, 'Боец-501-376', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11377, 'Боец-501-377', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11378, 'Боец-501-378', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11379, 'Боец-501-379', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11380, 'Боец-501-380', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11381, 'Боец-501-381', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11382, 'Боец-501-382', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11383, 'Боец-501-383', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11384, 'Боец-501-384', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11385, 'Боец-501-385', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11386, 'Боец-501-386', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11387, 'Боец-501-387', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11388, 'Боец-501-388', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11389, 'Боец-501-389', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11390, 'Боец-501-390', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11391, 'Боец-501-391', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11392, 'Боец-501-392', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11393, 'Боец-501-393', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11394, 'Боец-501-394', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11395, 'Боец-501-395', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11396, 'Боец-501-396', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11397, 'Боец-501-397', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11398, 'Боец-501-398', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11399, 'Боец-501-399', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11400, 'Боец-501-400', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11401, 'Боец-501-401', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11402, 'Боец-501-402', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11403, 'Боец-501-403', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11404, 'Боец-501-404', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11405, 'Боец-501-405', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11406, 'Боец-501-406', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11407, 'Боец-501-407', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11408, 'Боец-501-408', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11409, 'Боец-501-409', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11410, 'Боец-501-410', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11411, 'Боец-501-411', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11412, 'Боец-501-412', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11413, 'Боец-501-413', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11414, 'Боец-501-414', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11415, 'Боец-501-415', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11416, 'Боец-501-416', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11417, 'Боец-501-417', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11418, 'Боец-501-418', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11419, 'Боец-501-419', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11420, 'Боец-501-420', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11421, 'Боец-501-421', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11422, 'Боец-501-422', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11423, 'Боец-501-423', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11424, 'Боец-501-424', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11425, 'Боец-501-425', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11426, 'Боец-501-426', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11427, 'Боец-501-427', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11428, 'Боец-501-428', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11429, 'Боец-501-429', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11430, 'Боец-501-430', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11431, 'Боец-501-431', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11432, 'Боец-501-432', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11433, 'Боец-501-433', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11434, 'Боец-501-434', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11435, 'Боец-501-435', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11436, 'Боец-501-436', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11437, 'Боец-501-437', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11438, 'Боец-501-438', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11439, 'Боец-501-439', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11440, 'Боец-501-440', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11441, 'Боец-501-441', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11442, 'Боец-501-442', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11443, 'Боец-501-443', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11444, 'Боец-501-444', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11445, 'Боец-501-445', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11446, 'Боец-501-446', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11447, 'Боец-501-447', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11448, 'Боец-501-448', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11449, 'Боец-501-449', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11450, 'Боец-501-450', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11451, 'Боец-501-451', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11452, 'Боец-501-452', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11453, 'Боец-501-453', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11454, 'Боец-501-454', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11455, 'Боец-501-455', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11456, 'Боец-501-456', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11457, 'Боец-501-457', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11458, 'Боец-501-458', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11459, 'Боец-501-459', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11460, 'Боец-501-460', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11461, 'Боец-501-461', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11462, 'Боец-501-462', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11463, 'Боец-501-463', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11464, 'Боец-501-464', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11465, 'Боец-501-465', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11466, 'Боец-501-466', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11467, 'Боец-501-467', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11468, 'Боец-501-468', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11469, 'Боец-501-469', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11470, 'Боец-501-470', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11471, 'Боец-501-471', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11472, 'Боец-501-472', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11473, 'Боец-501-473', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11474, 'Боец-501-474', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11475, 'Боец-501-475', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11476, 'Боец-501-476', 1919, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11477, 'Боец-501-477', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11478, 'Боец-501-478', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11479, 'Боец-501-479', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11480, 'Боец-501-480', 1923, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11481, 'Боец-501-481', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11482, 'Боец-501-482', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11483, 'Боец-501-483', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11484, 'Боец-501-484', 1920, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11485, 'Боец-501-485', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11486, 'Боец-501-486', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11487, 'Боец-501-487', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11488, 'Боец-501-488', 1924, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11489, 'Боец-501-489', 1925, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11490, 'Боец-501-490', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11491, 'Боец-501-491', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11492, 'Боец-501-492', 1921, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11493, 'Боец-501-493', 1922, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11494, 'Боец-501-494', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11495, 'Боец-501-495', 1924, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11496, 'Боец-501-496', 1925, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11497, 'Боец-501-497', 1919, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11498, 'Боец-501-498', 1920, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11499, 'Боец-501-499', 1921, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11500, 'Боец-501-500', 1922, 'женский', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');
INSERT INTO game_hidden.soldier VALUES (11501, 'Боец-501-501', 1923, 'мужской', 'рядовой', 'пехота', 'Челябинск', 'жив', '1945-04-02', 'стрелок');


--
-- Data for Name: soldier_medal; Type: TABLE DATA; Schema: game_hidden; Owner: postgres
--

INSERT INTO game_hidden.soldier_medal VALUES (7, 1, '1943-02-05');
INSERT INTO game_hidden.soldier_medal VALUES (8, 3, '1943-05-20');
INSERT INTO game_hidden.soldier_medal VALUES (6, 2, '1942-11-07');
INSERT INTO game_hidden.soldier_medal VALUES (9, 4, '1943-09-01');
INSERT INTO game_hidden.soldier_medal VALUES (10, 7, '1944-02-15');
INSERT INTO game_hidden.soldier_medal VALUES (11, 2, '1944-09-05');
INSERT INTO game_hidden.soldier_medal VALUES (12, 8, '1944-07-20');
INSERT INTO game_hidden.soldier_medal VALUES (13, 1, '1945-01-10');
INSERT INTO game_hidden.soldier_medal VALUES (15, 5, '1944-05-05');
INSERT INTO game_hidden.soldier_medal VALUES (1, 3, '1942-08-14');
INSERT INTO game_hidden.soldier_medal VALUES (2, 4, '1943-03-22');
INSERT INTO game_hidden.soldier_medal VALUES (3, 3, '1942-09-15');
INSERT INTO game_hidden.soldier_medal VALUES (14, 3, '1942-05-10');
INSERT INTO game_hidden.soldier_medal VALUES (1, 2, '1943-05-10');
INSERT INTO game_hidden.soldier_medal VALUES (1, 5, '1944-05-15');
INSERT INTO game_hidden.soldier_medal VALUES (16, 2, '1943-02-20');
INSERT INTO game_hidden.soldier_medal VALUES (16, 3, '1942-12-01');
INSERT INTO game_hidden.soldier_medal VALUES (42, 3, '1942-01-25');
INSERT INTO game_hidden.soldier_medal VALUES (2, 6, '1943-01-10');
INSERT INTO game_hidden.soldier_medal VALUES (7, 6, '1943-01-28');
INSERT INTO game_hidden.soldier_medal VALUES (4, 2, '1943-08-25');
INSERT INTO game_hidden.soldier_medal VALUES (13, 3, '1943-09-10');
INSERT INTO game_hidden.soldier_medal VALUES (13, 4, '1944-03-15');
INSERT INTO game_hidden.soldier_medal VALUES (4, 3, '1943-09-15');
INSERT INTO game_hidden.soldier_medal VALUES (6, 4, '1943-08-30');
INSERT INTO game_hidden.soldier_medal VALUES (15, 2, '1943-10-05');
INSERT INTO game_hidden.soldier_medal VALUES (10006, 2, '1943-01-15');
INSERT INTO game_hidden.soldier_medal VALUES (10006, 3, '1942-05-09');
INSERT INTO game_hidden.soldier_medal VALUES (10007, 6, '1943-02-10');


--
-- Data for Name: battle; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle VALUES (1, 'Оборона Брестской крепости', '1941-06-22', '1941-06-29', 'Брест', 'сдерживание противника', 'стратегическая', 'тактическая ничья');
INSERT INTO public.battle VALUES (2, 'Битва за Москву', '1941-09-30', '1942-04-20', 'Москва', 'победа СССР', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (3, 'Сталинградская битва', '1942-07-17', '1943-02-02', 'Сталинград', 'окружение армии Паулюса', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (4, 'Курская битва', '1943-07-05', '1943-08-23', 'Курск', 'разгром немецких танковых сил', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (5, 'Операция "Багратион"', '1944-06-23', '1944-08-29', 'Белоруссия', 'освобождение Белоруссии', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (6, 'Блокада Ленинграда', '1941-09-08', '1944-01-27', 'Ленинград', 'прорыв блокады', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (7, 'Оборона Севастополя', '1941-10-30', '1942-07-04', 'Севастополь', 'временная потеря города', 'тактическая', 'поражение СССР');
INSERT INTO public.battle VALUES (8, 'Битва за Берлин', '1945-04-16', '1945-05-08', 'Берлин', 'взятие столицы Рейха', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (9, 'Висло-Одерская операция', '1945-01-12', '1945-02-03', 'Польша', 'освобождение Польши', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (10, 'Будапештская операция', '1944-10-29', '1945-02-13', 'Венгрия', 'капитуляция гарнизона', 'тактическая', 'победа СССР');
INSERT INTO public.battle VALUES (11, 'Ржевская битва', '1942-01-08', '1943-03-31', 'Ржев', 'тактическая победа вермахта', 'фронтовая', 'поражение СССР');
INSERT INTO public.battle VALUES (12, 'Оборона Заполярья', '1941-06-29', '1944-10-01', 'Мурманск', 'срыв плана "Серебряная лисица"', 'тактическая', 'победа СССР');
INSERT INTO public.battle VALUES (13, 'Харьковская операция', '1942-05-12', '1942-05-28', 'Харьков', 'окружение советских войск', 'фронтовая', 'поражение СССР');
INSERT INTO public.battle VALUES (14, 'Смоленское сражение', '1941-07-10', '1941-09-10', 'Смоленск', 'задержка наступления на Москву', 'стратегическая', 'тактическая ничья');
INSERT INTO public.battle VALUES (15, 'Битва за Днепр', '1943-08-26', '1943-12-23', 'Днепр', 'освобождение Киева', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (17, 'Таллинский переход', '1941-08-27', '1941-08-30', 'Балтийское море', 'эвакуация флота', 'тактическая', 'тактическая ничья');
INSERT INTO public.battle VALUES (18, 'Демянская операция', '1942-02-20', '1942-05-20', 'Новгородская обл.', 'окружение демянской группировки', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (19, 'Прорыв блокады Ленинграда', '1943-01-12', '1943-01-30', 'Ленинград', 'операция "Искра"', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (20, 'Корсунь-Шевченковская операция', '1944-01-24', '1944-02-17', 'Украина', 'разгром группировки вермахта', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (21, 'Битва за Воронеж', '1942-06-28', '1943-01-25', 'Воронеж', 'освобождение города', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (22, 'Керченско-Эльтигенская операция', '1943-10-31', '1943-12-11', 'Керчь', 'плацдарм для Крыма', 'тактическая', 'победа СССР');
INSERT INTO public.battle VALUES (23, 'Балатонская операция', '1945-03-06', '1945-03-15', 'Венгрия', 'отражение контрудара', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (24, 'Восточно-Прусская операция', '1945-01-13', '1945-04-25', 'Кёнигсберг', 'ликвидация группировки', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (25, 'Маньчжурская операция', '1945-08-09', '1945-09-02', 'Маньчжурия', 'разгром Квантунской армии', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (26, 'Битва за Кавказ', '1942-07-25', '1943-10-09', 'Кавказ', 'освобождение нефтяных районов', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (27, 'Оборона Тулы', '1941-10-24', '1941-12-05', 'Тула', 'срыв плана окружения Москвы', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (29, 'Пражская операция', '1945-05-06', '1945-05-11', 'Прага', 'освобождение Чехословакии', 'фронтовая', 'победа СССР');
INSERT INTO public.battle VALUES (30, 'Битва при Дебрецене', '1944-10-06', '1944-10-29', 'Венгрия', 'прорыв к Будапешту', 'тактическая', 'победа СССР');
INSERT INTO public.battle VALUES (31, 'Операция "Уран"', '1942-11-19', '1943-02-02', 'Сталинград', 'окружение 6-й армии', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (32, 'Освобождение Киева', '1943-11-03', '1943-11-13', 'Киев', 'освобождение столицы УССР', 'стратегическая', 'победа СССР');
INSERT INTO public.battle VALUES (33, 'Освобождение Минска', '1944-06-29', '1944-07-04', 'Минск', 'освобождение столицы БССР', 'стратегическая', 'победа СССР');


--
-- Data for Name: battle_enemy_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle_enemy_unit VALUES (3, 1);
INSERT INTO public.battle_enemy_unit VALUES (4, 2);
INSERT INTO public.battle_enemy_unit VALUES (14, 5);
INSERT INTO public.battle_enemy_unit VALUES (8, 3);
INSERT INTO public.battle_enemy_unit VALUES (11, 9);
INSERT INTO public.battle_enemy_unit VALUES (20, 10);
INSERT INTO public.battle_enemy_unit VALUES (12, 11);
INSERT INTO public.battle_enemy_unit VALUES (18, 13);
INSERT INTO public.battle_enemy_unit VALUES (14, 14);
INSERT INTO public.battle_enemy_unit VALUES (3, 17);
INSERT INTO public.battle_enemy_unit VALUES (4, 18);
INSERT INTO public.battle_enemy_unit VALUES (3, 19);
INSERT INTO public.battle_enemy_unit VALUES (6, 20);
INSERT INTO public.battle_enemy_unit VALUES (7, 21);
INSERT INTO public.battle_enemy_unit VALUES (4, 22);
INSERT INTO public.battle_enemy_unit VALUES (3, 23);
INSERT INTO public.battle_enemy_unit VALUES (2, 24);
INSERT INTO public.battle_enemy_unit VALUES (26, 25);
INSERT INTO public.battle_enemy_unit VALUES (14, 26);
INSERT INTO public.battle_enemy_unit VALUES (18, 27);
INSERT INTO public.battle_enemy_unit VALUES (7, 28);
INSERT INTO public.battle_enemy_unit VALUES (26, 29);
INSERT INTO public.battle_enemy_unit VALUES (4, 30);
INSERT INTO public.battle_enemy_unit VALUES (5, 32);
INSERT INTO public.battle_enemy_unit VALUES (18, 33);
INSERT INTO public.battle_enemy_unit VALUES (4, 35);
INSERT INTO public.battle_enemy_unit VALUES (5, 36);
INSERT INTO public.battle_enemy_unit VALUES (30, 37);
INSERT INTO public.battle_enemy_unit VALUES (12, 38);
INSERT INTO public.battle_enemy_unit VALUES (20, 39);
INSERT INTO public.battle_enemy_unit VALUES (7, 40);
INSERT INTO public.battle_enemy_unit VALUES (3, 51);
INSERT INTO public.battle_enemy_unit VALUES (4, 47);
INSERT INTO public.battle_enemy_unit VALUES (18, 53);
INSERT INTO public.battle_enemy_unit VALUES (24, 54);
INSERT INTO public.battle_enemy_unit VALUES (4, 55);
INSERT INTO public.battle_enemy_unit VALUES (7, 56);
INSERT INTO public.battle_enemy_unit VALUES (20, 57);
INSERT INTO public.battle_enemy_unit VALUES (3, 58);
INSERT INTO public.battle_enemy_unit VALUES (26, 59);
INSERT INTO public.battle_enemy_unit VALUES (4, 60);
INSERT INTO public.battle_enemy_unit VALUES (6, 50);
INSERT INTO public.battle_enemy_unit VALUES (2, 42);
INSERT INTO public.battle_enemy_unit VALUES (3, 43);
INSERT INTO public.battle_enemy_unit VALUES (11, 44);
INSERT INTO public.battle_enemy_unit VALUES (6, 45);
INSERT INTO public.battle_enemy_unit VALUES (5, 46);
INSERT INTO public.battle_enemy_unit VALUES (5, 49);
INSERT INTO public.battle_enemy_unit VALUES (26, 41);
INSERT INTO public.battle_enemy_unit VALUES (10, 61);
INSERT INTO public.battle_enemy_unit VALUES (1, 16);
INSERT INTO public.battle_enemy_unit VALUES (24, 8);
INSERT INTO public.battle_enemy_unit VALUES (4, 8);
INSERT INTO public.battle_enemy_unit VALUES (25, 62);
INSERT INTO public.battle_enemy_unit VALUES (31, 1);
INSERT INTO public.battle_enemy_unit VALUES (31, 19);
INSERT INTO public.battle_enemy_unit VALUES (32, 26);
INSERT INTO public.battle_enemy_unit VALUES (33, 6);
INSERT INTO public.battle_enemy_unit VALUES (33, 9);
INSERT INTO public.battle_enemy_unit VALUES (13, 9);
INSERT INTO public.battle_enemy_unit VALUES (13, 17);


--
-- Data for Name: battle_military_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.battle_military_unit VALUES (1, 15);
INSERT INTO public.battle_military_unit VALUES (2, 1);
INSERT INTO public.battle_military_unit VALUES (2, 6);
INSERT INTO public.battle_military_unit VALUES (3, 2);
INSERT INTO public.battle_military_unit VALUES (3, 13);
INSERT INTO public.battle_military_unit VALUES (3, 18);
INSERT INTO public.battle_military_unit VALUES (3, 26);
INSERT INTO public.battle_military_unit VALUES (4, 5);
INSERT INTO public.battle_military_unit VALUES (4, 20);
INSERT INTO public.battle_military_unit VALUES (4, 23);
INSERT INTO public.battle_military_unit VALUES (4, 29);
INSERT INTO public.battle_military_unit VALUES (5, 3);
INSERT INTO public.battle_military_unit VALUES (5, 8);
INSERT INTO public.battle_military_unit VALUES (5, 9);
INSERT INTO public.battle_military_unit VALUES (6, 14);
INSERT INTO public.battle_military_unit VALUES (6, 19);
INSERT INTO public.battle_military_unit VALUES (6, 30);
INSERT INTO public.battle_military_unit VALUES (7, 12);
INSERT INTO public.battle_military_unit VALUES (8, 4);
INSERT INTO public.battle_military_unit VALUES (8, 8);
INSERT INTO public.battle_military_unit VALUES (9, 3);
INSERT INTO public.battle_military_unit VALUES (9, 4);
INSERT INTO public.battle_military_unit VALUES (10, 28);
INSERT INTO public.battle_military_unit VALUES (11, 1);
INSERT INTO public.battle_military_unit VALUES (11, 11);
INSERT INTO public.battle_military_unit VALUES (11, 15);
INSERT INTO public.battle_military_unit VALUES (12, 14);
INSERT INTO public.battle_military_unit VALUES (13, 17);
INSERT INTO public.battle_military_unit VALUES (14, 1);
INSERT INTO public.battle_military_unit VALUES (14, 19);
INSERT INTO public.battle_military_unit VALUES (15, 2);
INSERT INTO public.battle_military_unit VALUES (15, 21);
INSERT INTO public.battle_military_unit VALUES (17, 15);
INSERT INTO public.battle_military_unit VALUES (18, 7);
INSERT INTO public.battle_military_unit VALUES (18, 14);
INSERT INTO public.battle_military_unit VALUES (19, 7);
INSERT INTO public.battle_military_unit VALUES (20, 3);
INSERT INTO public.battle_military_unit VALUES (20, 17);
INSERT INTO public.battle_military_unit VALUES (21, 2);
INSERT INTO public.battle_military_unit VALUES (22, 16);
INSERT INTO public.battle_military_unit VALUES (23, 8);
INSERT INTO public.battle_military_unit VALUES (23, 28);
INSERT INTO public.battle_military_unit VALUES (24, 9);
INSERT INTO public.battle_military_unit VALUES (24, 10);
INSERT INTO public.battle_military_unit VALUES (25, 25);
INSERT INTO public.battle_military_unit VALUES (26, 28);
INSERT INTO public.battle_military_unit VALUES (27, 22);
INSERT INTO public.battle_military_unit VALUES (29, 3);
INSERT INTO public.battle_military_unit VALUES (30, 28);
INSERT INTO public.battle_military_unit VALUES (4, 3);
INSERT INTO public.battle_military_unit VALUES (18, 17);
INSERT INTO public.battle_military_unit VALUES (29, 17);
INSERT INTO public.battle_military_unit VALUES (3, 21);
INSERT INTO public.battle_military_unit VALUES (31, 2);
INSERT INTO public.battle_military_unit VALUES (31, 21);
INSERT INTO public.battle_military_unit VALUES (31, 26);
INSERT INTO public.battle_military_unit VALUES (32, 3);
INSERT INTO public.battle_military_unit VALUES (32, 21);
INSERT INTO public.battle_military_unit VALUES (33, 8);
INSERT INTO public.battle_military_unit VALUES (33, 9);


--
-- Data for Name: enemy_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.enemy_unit VALUES (1, '6-я армия', 'пехотная', 'Фридрих Паулюс', 'Сталинград', '1939-10-10', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (3, '1-я танковая дивизия СС "Лейбштандарт Адольф Гитлер"', 'СС', 'Теодор Виш', 'Харьков', '1933-11-09', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (5, '56-й танковый корпус', 'танковая', 'Фердинанд Шааль', 'Ржев', '1941-02-01', '1944-06-22');
INSERT INTO public.enemy_unit VALUES (6, 'Группа армий "Центр"', 'пехотная', 'Гюнтер фон Клюге', 'Смоленск', '1941-06-22', '1945-04-28');
INSERT INTO public.enemy_unit VALUES (7, '502-й тяжёлый танковый батальон', 'танковая', 'Отто Кариус', 'Нарва', '1942-05-01', '1945-05-01');
INSERT INTO public.enemy_unit VALUES (8, 'Дивизия "Великая Германия"', 'пехотная', 'Вальтер Хёрнлайн', 'Курск', '1942-04-12', '1945-04-25');
INSERT INTO public.enemy_unit VALUES (9, '9-я армия', 'пехотная', 'Вальтер Модель', 'Ржев', '1940-05-15', '1945-04-20');
INSERT INTO public.enemy_unit VALUES (10, '5-я танковая дивизия СС "Викинг"', 'СС', 'Герберт Отто Гилле', 'Украина', '1940-12-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (12, '78-я штурмовая дивизия', 'пехотная', 'Ганс Траут', 'Орёл', '1942-08-01', '1944-07-03');
INSERT INTO public.enemy_unit VALUES (13, '502-й артиллерийский полк', 'артиллерийская', 'Фриц Штрахвиц', 'Демянск', '1941-06-22', '1944-02-28');
INSERT INTO public.enemy_unit VALUES (14, '3-я горнострелковая дивизия', 'пехотная', 'Юлиус Рингель', 'Кавказ', '1938-04-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (15, 'Боевая группа "Пайпер"', 'танковая', 'Йоахим Пайпер', 'Арденны', '1944-12-10', '1945-01-22');
INSERT INTO public.enemy_unit VALUES (16, 'Бранденбург-800', 'СС', 'Теодор фон Хиппель', 'Восточный фронт', '1939-10-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (17, 'Дивизия "Мёртвая голова"', 'СС', 'Теодор Эйке', 'Харьков', '1939-11-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (18, '505-й тяжёлый танковый батальон', 'танковая', 'Эрнст Баркман', 'Курск', '1943-01-01', '1945-04-01');
INSERT INTO public.enemy_unit VALUES (19, '4-я танковая армия', 'танковая', 'Герман Гот', 'Сталинград', '1941-02-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (20, '16-я армия', 'пехотная', 'Эрнст Буш', 'Ленинград', '1939-10-01', '1944-06-22');
INSERT INTO public.enemy_unit VALUES (21, '11-я армия', 'пехотная', 'Эрих фон Манштейн', 'Крым', '1940-10-01', '1944-05-12');
INSERT INTO public.enemy_unit VALUES (22, '503-й тяжёлый танковый батальон', 'танковая', 'Клеменс Хетцель', 'Курск', '1942-05-01', '1945-04-16');
INSERT INTO public.enemy_unit VALUES (23, 'Дивизия СС "Дас Райх"', 'СС', 'Вальтер Крюгер', 'Харьков', '1939-10-10', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (24, 'Эскадра JG3 "Удет"', 'авиационная', 'Вальтер Даль', 'Сталинград', '1939-05-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (25, '257-я пехотная дивизия', 'пехотная', 'Карл Шаландер', 'Кавказ', '1939-08-01', '1944-11-20');
INSERT INTO public.enemy_unit VALUES (26, 'Группа армий "Юг"', 'пехотная', 'Герд фон Рундштедт', 'Украина', '1941-06-22', '1944-09-01');
INSERT INTO public.enemy_unit VALUES (27, '17-я танковая дивизия', 'танковая', 'Ганс-Юрген фон Арним', 'Смоленск', '1940-11-01', '1944-08-01');
INSERT INTO public.enemy_unit VALUES (28, '22-я пехотная дивизия', 'пехотная', 'Фридрих-Вильгельм Мюллер', 'Крым', '1935-10-01', '1944-05-12');
INSERT INTO public.enemy_unit VALUES (29, '1-я горнострелковая дивизия', 'пехотная', 'Хуберт Ланц', 'Кавказ', '1938-04-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (30, '505-й инженерный батальон', 'СС', 'Вальтер Шимана', 'Курск', '1942-03-01', '1943-08-20');
INSERT INTO public.enemy_unit VALUES (31, 'Боевая группа "Фельдхернхалле"', 'танковая', 'Ульрих Клеман', 'Будапешт', '1944-09-01', '1945-02-11');
INSERT INTO public.enemy_unit VALUES (32, 'Эскадра KG55 "Гриф"', 'авиационная', 'Эрих Хоффман', 'Орёл', '1939-09-01', '1944-07-03');
INSERT INTO public.enemy_unit VALUES (33, '707-я пехотная дивизия', 'пехотная', 'Густав Хёне', 'Белоруссия', '1941-05-01', '1944-06-28');
INSERT INTO public.enemy_unit VALUES (36, '201-я охранная дивизия', 'пехотная', 'Альфред Якоби', 'Белоруссия', '1941-06-22', '1944-07-01');
INSERT INTO public.enemy_unit VALUES (37, 'Боевая группа "Шульц"', 'СС', 'Отто Шульц', 'Курляндия', '1944-10-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (38, '5-я горнострелковая дивизия', 'пехотная', 'Юлиус Рингель', 'Карелия', '1940-11-01', '1944-09-19');
INSERT INTO public.enemy_unit VALUES (39, '8-я танковая дивизия', 'танковая', 'Вернер Фрибе', 'Украина', '1939-10-01', '1944-03-20');
INSERT INTO public.enemy_unit VALUES (40, 'Эскадра KG53 "Легион Кондор"', 'авиационная', 'Герберт Илефельд', 'Крым', '1939-09-01', '1944-05-12');
INSERT INTO public.enemy_unit VALUES (41, '97-я егерская дивизия', 'пехотная', 'Эрих Рёпке', 'Кавказ', '1940-11-01', '1944-09-01');
INSERT INTO public.enemy_unit VALUES (42, '3-я танковая дивизия', 'танковая', 'Фридрих Кюн', 'Москва', '1935-10-01', '1943-03-20');
INSERT INTO public.enemy_unit VALUES (43, 'Эскадра KG76', 'авиационная', 'Вольфганг Швайкхард', 'Сталинград', '1939-09-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (44, '299-я пехотная дивизия', 'пехотная', 'Йозеф Харпе', 'Ржев', '1940-02-01', '1944-06-28');
INSERT INTO public.enemy_unit VALUES (45, 'Дивизия СС "Нордланд"', 'СС', 'Фриц фон Шольц', 'Ленинград', '1943-03-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (46, '501-й тяжёлый танковый батальон', 'танковая', 'Эрих Лёве', 'Варшава', '1942-05-01', '1945-01-17');
INSERT INTO public.enemy_unit VALUES (47, '12-я танковая дивизия', 'танковая', 'Йозеф Харпе', 'Курск', '1940-10-01', '1944-08-20');
INSERT INTO public.enemy_unit VALUES (48, 'Эскадра JG51 "Мёльдерс"', 'авиационная', 'Вернер Мёльдерс', 'Смоленск', '1939-11-01', '1944-07-03');
INSERT INTO public.enemy_unit VALUES (50, 'Группа армий "Север"', 'пехотная', 'Вильгельм фон Лееб', 'Ленинград', '1941-06-22', '1944-01-01');
INSERT INTO public.enemy_unit VALUES (51, '10-я танковая дивизия', 'танковая', 'Фердинанд Шааль', 'Сталинград', '1939-04-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (52, 'Эскадра KG4 "Генерал Вефер"', 'авиационная', 'Ганс-Йоахим Райнеке', 'Орёл', '1939-05-01', '1944-07-01');
INSERT INTO public.enemy_unit VALUES (53, '252-я пехотная дивизия', 'пехотная', 'Пауль Дрекман', 'Ржев', '1939-08-01', '1944-06-28');
INSERT INTO public.enemy_unit VALUES (54, 'Боевая группа "Штайнер"', 'танковая', 'Феликс Штайнер', 'Курляндия', '1944-10-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (55, 'Эскадра KG27 "Бёльке"', 'авиационная', 'Генрих фон Риттер', 'Курск', '1939-09-01', '1944-04-01');
INSERT INTO public.enemy_unit VALUES (56, '131-я пехотная дивизия', 'пехотная', 'Фридрих-Вильгельм Хёнике', 'Крым', '1940-10-01', '1944-05-12');
INSERT INTO public.enemy_unit VALUES (57, 'Дивизия СС "Флориан Гайер"', 'СС', 'Йоахим Райпе', 'Украина', '1943-06-01', '1945-04-20');
INSERT INTO public.enemy_unit VALUES (58, '23-я танковая дивизия', 'танковая', 'Ханс фон Бойнебург-Ленгсфельд', 'Сталинград', '1941-09-01', '1943-02-02');
INSERT INTO public.enemy_unit VALUES (59, 'Эскадра JG77 "Герц Ас"', 'авиационная', 'Йоханнес Штейнхофф', 'Кубань', '1939-05-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (60, '337-я пехотная дивизия', 'пехотная', 'Карл Бек-Беренс', 'Курск', '1941-12-01', '1944-08-20');
INSERT INTO public.enemy_unit VALUES (61, '18-я дивизия СС "Хорст Вессель"', 'СС', 'Август-Вильгельм Трабандт', 'Венгрия', '1944-01-25', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (2, 'Армейская группа "Кемпф"', 'танковая', 'Вернер Кемпф', 'Курск', '1943-03-01', '1943-08-20');
INSERT INTO public.enemy_unit VALUES (35, 'Эскадра StG2 "Иммельман"', 'авиационная', 'Ханс-Ульрих Рудель', 'Курск', '1943-01-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (4, 'Люфтваффе: эскадра JG52', 'авиационная', 'Герман Граф', 'Кубань', '1941-06-22', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (11, 'Эскадра JG54 "Зелёное сердце"', 'авиационная', 'Ханс Траутлофт', 'Ленинград', '1939-02-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (49, '205-я пехотная дивизия', 'пехотная', 'Эрнст Хааке', 'Белоруссия', '1939-08-01', '1945-05-08');
INSERT INTO public.enemy_unit VALUES (62, 'Квантунская армия', 'пехотная', 'Отодзо Ямада', 'Маньчжурия', '1919-04-12', '1945-09-02');
INSERT INTO public.enemy_unit VALUES (63, '19-я армия', 'резервная', 'Фридрих Визе', 'Франция', '1943-08-26', NULL);
INSERT INTO public.enemy_unit VALUES (64, '1-я парашютная армия', 'резервная', 'Курт Штудент', 'Нидерланды', '1944-09-04', NULL);


--
-- Data for Name: equipment; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.equipment VALUES (1, 1, 'оружие', 'Винтовка Мосина', 1200, '1942-03-01');
INSERT INTO public.equipment VALUES (3, 2, 'медицина', 'Аптечки полевые', 350, '1943-01-10');
INSERT INTO public.equipment VALUES (4, 2, 'артиллерия', '76-мм дивизионная пушка ЗИС-3', 24, '1942-11-10');
INSERT INTO public.equipment VALUES (5, 3, 'танки', 'Т-34', 58, '1943-07-05');
INSERT INTO public.equipment VALUES (7, 5, 'самолёты', 'Ил-2', 45, '1943-05-01');
INSERT INTO public.equipment VALUES (8, 6, 'реактивные снаряды', 'М-31', 1500, '1942-12-01');
INSERT INTO public.equipment VALUES (9, 7, 'инженерное', 'Сапёрная лопатка', 850, '1943-08-14');
INSERT INTO public.equipment VALUES (10, 8, 'танки', 'ИС-2', 42, '1944-10-01');
INSERT INTO public.equipment VALUES (11, 9, 'авиабомбы', 'ФАБ-100', 3200, '1943-09-05');
INSERT INTO public.equipment VALUES (12, 10, 'противотанковые', 'ПТРД', 68, '1944-02-28');
INSERT INTO public.equipment VALUES (13, 1, 'связь', 'Радиостанция РБМ', 15, '1942-05-10');
INSERT INTO public.equipment VALUES (14, 2, 'медицина', 'Плазменные флаконы', 480, '1943-12-01');
INSERT INTO public.equipment VALUES (20, 6, 'боеприпасы', 'Патроны 7.62 мм', 20000, '1942-12-01');
INSERT INTO public.equipment VALUES (6, 4, 'реактивная артиллерия', 'БМ-13 "Катюша"', 12, '1944-01-15');
INSERT INTO public.equipment VALUES (22, 12, 'миномёты', '82-мм батальонный миномёт БМ-37', 18, '1941-10-25');
INSERT INTO public.equipment VALUES (23, 12, 'миномёты', '50-мм ротный миномёт РМ-38', 24, '1942-04-12');
INSERT INTO public.equipment VALUES (2, 1, 'боеприпасы', 'Патроны 7.62 мм', 35000, '1941-11-18');
INSERT INTO public.equipment VALUES (15, 2, 'боеприпасы', 'Патроны 7.62 мм', 80000, '1942-07-22');
INSERT INTO public.equipment VALUES (16, 13, 'боеприпасы', 'Патроны 7.62 мм', 2500, '1942-09-14');
INSERT INTO public.equipment VALUES (17, 18, 'боеприпасы', 'Патроны 7.62 мм', 6000, '1942-06-18');
INSERT INTO public.equipment VALUES (18, 21, 'боеприпасы', 'Патроны 7.62 мм', 12000, '1942-10-08');
INSERT INTO public.equipment VALUES (19, 26, 'боеприпасы', 'Патроны 7.62 мм', 28000, '1942-08-25');
INSERT INTO public.equipment VALUES (21, 13, 'медицина', 'Аптечки полевые', 180, '1942-09-20');
INSERT INTO public.equipment VALUES (24, 12, 'медицина', 'Аптечки полевые', 220, '1941-12-03');
INSERT INTO public.equipment VALUES (25, 4, 'оружие', 'Снайперская винтовка СВТ-40', 85, '1943-04-05');
INSERT INTO public.equipment VALUES (26, 8, 'связь', 'Радиостанция РБМ-5', 22, '1943-05-18');
INSERT INTO public.equipment VALUES (27, 9, 'оружие', 'Пистолет-пулемёт ППШ-41', 140, '1943-01-10');
INSERT INTO public.equipment VALUES (28, 3, 'связь', 'Танковая радиостанция 9-Р', 45, '1943-02-12');
INSERT INTO public.equipment VALUES (29, 5, 'медицина', 'Аптечки бортовые', 190, '1942-09-12');
INSERT INTO public.equipment VALUES (30, 23, 'инженерное', 'Миноискатель ВИМ-203', 64, '1943-06-02');
INSERT INTO public.equipment VALUES (31, 29, 'боеприпасы', 'Патроны 7.62 мм', 18000, '1943-05-14');
INSERT INTO public.equipment VALUES (32, 3, 'боеприпасы', 'Снаряды 76 мм', 4200, '1943-07-01');
INSERT INTO public.equipment VALUES (33, 20, 'медицина', 'Индивидуальный пакет ППИ-1', 310, '1943-06-15');
INSERT INTO public.equipment VALUES (34, 26, 'артиллерия', '45-мм противотанковая пушка', 16, '1942-07-18');
INSERT INTO public.equipment VALUES (35, 1, 'артиллерия', '122-мм гаубица М-30', 12, '1941-09-12');
INSERT INTO public.equipment VALUES (36, 1, 'боеприпасы', 'Патроны 7.62 мм (доп.)', 42000, '1942-05-28');
INSERT INTO public.equipment VALUES (37, 2, 'боеприпасы', 'Снаряды 76 мм', 15000, '1942-10-14');
INSERT INTO public.equipment VALUES (38, 12, 'боеприпасы', 'Патроны 7.62 мм', 22000, '1941-11-05');
INSERT INTO public.equipment VALUES (39, 13, 'боеприпасы', 'Патроны 7.62 мм (повтор.)', 3500, '1942-11-09');
INSERT INTO public.equipment VALUES (40, 21, 'боеприпасы', 'Реактивные снаряды М-13', 6000, '1943-01-20');
INSERT INTO public.equipment VALUES (41, 12, 'оружие', 'Винтовка СВТ-40', 320, '1941-10-18');
INSERT INTO public.equipment VALUES (42, 7, 'оружие', 'Пистолет-пулемёт ППШ-41', 480, '1942-04-02');
INSERT INTO public.equipment VALUES (43, 2, 'боеприпасы', 'Мины 82 мм', 26000, '1942-12-03');


--
-- Data for Name: equipment_assignment; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.equipment_assignment VALUES (1, 1, 1, '1942-03-02', 1);
INSERT INTO public.equipment_assignment VALUES (2, 1, 2, '1942-03-02', 120);
INSERT INTO public.equipment_assignment VALUES (3, 2, 3, '1943-01-12', 5);
INSERT INTO public.equipment_assignment VALUES (4, 4, 5, '1943-07-10', 1);
INSERT INTO public.equipment_assignment VALUES (5, 7, 4, '1942-11-15', 1);
INSERT INTO public.equipment_assignment VALUES (6, 8, 25, '1943-04-10', 1);
INSERT INTO public.equipment_assignment VALUES (7, 6, 7, '1943-05-05', 1);
INSERT INTO public.equipment_assignment VALUES (8, 9, 9, '1943-08-15', 1);
INSERT INTO public.equipment_assignment VALUES (9, 10, 26, '1943-07-10', 1);
INSERT INTO public.equipment_assignment VALUES (10, 11, 27, '1944-09-10', 1);
INSERT INTO public.equipment_assignment VALUES (11, 12, 12, '1944-03-01', 1);
INSERT INTO public.equipment_assignment VALUES (12, 13, 28, '1943-02-15', 1);
INSERT INTO public.equipment_assignment VALUES (13, 15, 29, '1942-09-15', 3);
INSERT INTO public.equipment_assignment VALUES (14, 7, 3, '1943-01-11', 2);
INSERT INTO public.equipment_assignment VALUES (15, 7, 14, '1943-01-12', 4);
INSERT INTO public.equipment_assignment VALUES (16, 2, 14, '1943-01-13', 3);
INSERT INTO public.equipment_assignment VALUES (17, 14, 41, '1941-10-25', 1);
INSERT INTO public.equipment_assignment VALUES (18, 59, 42, '1943-06-15', 1);
INSERT INTO public.equipment_assignment VALUES (19, 10, 26, '1945-01-20', 1);
INSERT INTO public.equipment_assignment VALUES (20, 68, 40, '1943-02-01', 12);


--
-- Data for Name: equipment_audit; Type: TABLE DATA; Schema: public; Owner: postgres
--



--
-- Data for Name: medal; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.medal VALUES (1, 'Герой Советского Союза', '1934-04-16', 'За личные или коллективные заслуги перед государством');
INSERT INTO public.medal VALUES (2, 'Орден Красной Звезды', '1930-04-06', 'За большие заслуги в обороне СССР');
INSERT INTO public.medal VALUES (3, 'Медаль "За отвагу"', '1938-10-17', 'За личное мужество в бою');
INSERT INTO public.medal VALUES (4, 'Орден Отечественной войны', '1942-05-20', 'За храбрость в бою');
INSERT INTO public.medal VALUES (5, 'Медаль "За оборону Москвы"', '1944-05-01', 'Участникам обороны Москвы');
INSERT INTO public.medal VALUES (6, 'Медаль "За оборону Сталинграда"', '1942-12-22', 'Защитникам Сталинграда');
INSERT INTO public.medal VALUES (7, 'Орден Славы', '1943-11-08', 'За личный подвиг');
INSERT INTO public.medal VALUES (8, 'Медаль "Партизану Отечественной войны"', '1943-02-02', 'Партизанам и подпольщикам');
INSERT INTO public.medal VALUES (9, 'Орден Ушакова', '1944-03-03', 'За морские операции');
INSERT INTO public.medal VALUES (10, 'Медаль "За взятие Берлина"', '1945-06-09', 'Участникам штурма Берлина');


--
-- Data for Name: military_service; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.military_service VALUES (1, 1, 1, '1941-08-05', NULL);
INSERT INTO public.military_service VALUES (2, 2, 2, '1942-05-05', '1943-01-15');
INSERT INTO public.military_service VALUES (3, 3, 2, '1942-05-10', '1942-11-20');
INSERT INTO public.military_service VALUES (4, 4, 3, '1943-01-25', '1944-04-20');
INSERT INTO public.military_service VALUES (5, 5, 1, '1942-02-01', '1942-11-15');
INSERT INTO public.military_service VALUES (6, 6, 5, '1942-08-05', NULL);
INSERT INTO public.military_service VALUES (7, 7, 2, '1942-09-05', '1943-02-02');
INSERT INTO public.military_service VALUES (8, 8, 4, '1943-03-15', '1945-04-30');
INSERT INTO public.military_service VALUES (9, 9, 7, '1942-04-01', '1945-05-01');
INSERT INTO public.military_service VALUES (10, 10, 8, '1943-07-05', NULL);
INSERT INTO public.military_service VALUES (11, 11, 9, '1944-09-01', '1945-03-15');
INSERT INTO public.military_service VALUES (12, 12, 10, '1944-01-15', '1945-02-10');
INSERT INTO public.military_service VALUES (13, 13, 3, '1943-01-25', '1944-12-01');
INSERT INTO public.military_service VALUES (14, 14, 12, '1941-10-20', '1942-06-25');
INSERT INTO public.military_service VALUES (15, 15, 5, '1942-08-05', '1945-04-30');
INSERT INTO public.military_service VALUES (16, 16, 1, '1942-08-05', '1943-03-15');
INSERT INTO public.military_service VALUES (17, 17, 19, '1943-09-20', '1944-05-09');
INSERT INTO public.military_service VALUES (18, 18, 13, '1942-09-10', '1942-11-28');
INSERT INTO public.military_service VALUES (19, 19, 14, '1941-12-10', '1945-01-15');
INSERT INTO public.military_service VALUES (20, 20, 15, '1942-11-15', '1945-05-10');
INSERT INTO public.military_service VALUES (21, 21, 16, '1943-04-20', '1944-11-30');
INSERT INTO public.military_service VALUES (22, 22, 17, '1942-10-01', '1943-02-02');
INSERT INTO public.military_service VALUES (23, 23, 9, '1942-07-25', '1944-08-20');
INSERT INTO public.military_service VALUES (24, 24, 19, '1943-08-01', '1944-06-06');
INSERT INTO public.military_service VALUES (25, 25, 20, '1944-02-01', '1945-05-09');
INSERT INTO public.military_service VALUES (26, 26, 21, '1942-09-05', '1943-11-12');
INSERT INTO public.military_service VALUES (27, 27, 22, '1943-04-20', '1945-05-09');
INSERT INTO public.military_service VALUES (28, 28, 23, '1943-06-10', '1943-07-25');
INSERT INTO public.military_service VALUES (29, 29, 22, '1942-11-15', '1943-07-22');
INSERT INTO public.military_service VALUES (30, 30, 25, '1942-02-05', '1945-05-09');
INSERT INTO public.military_service VALUES (31, 31, 26, '1942-07-05', '1943-02-02');
INSERT INTO public.military_service VALUES (32, 32, 17, '1943-02-01', '1944-02-05');
INSERT INTO public.military_service VALUES (33, 33, 2, '1942-05-15', '1945-05-09');
INSERT INTO public.military_service VALUES (34, 34, 29, '1943-04-25', '1944-06-06');
INSERT INTO public.military_service VALUES (35, 35, 30, '1943-08-05', '1945-04-30');
INSERT INTO public.military_service VALUES (36, 36, 26, '1942-07-10', '1943-11-20');
INSERT INTO public.military_service VALUES (37, 37, 17, '1942-05-25', '1942-05-27');
INSERT INTO public.military_service VALUES (38, 38, 28, '1943-03-05', '1945-02-01');
INSERT INTO public.military_service VALUES (39, 39, 12, '1941-10-25', '1942-07-02');
INSERT INTO public.military_service VALUES (40, 40, 30, '1943-08-10', '1944-12-10');
INSERT INTO public.military_service VALUES (41, 41, 18, '1942-05-25', '1945-05-09');
INSERT INTO public.military_service VALUES (42, 42, 1, '1942-01-12', '1942-01-28');
INSERT INTO public.military_service VALUES (43, 43, 3, '1943-01-22', '1945-05-09');
INSERT INTO public.military_service VALUES (44, 44, 18, '1942-05-25', '1942-08-24');
INSERT INTO public.military_service VALUES (45, 45, 18, '1942-05-25', '1944-09-01');
INSERT INTO public.military_service VALUES (46, 46, 28, '1942-05-15', '1945-05-09');
INSERT INTO public.military_service VALUES (47, 47, 28, '1942-05-15', '1944-11-20');
INSERT INTO public.military_service VALUES (48, 48, 11, '1942-08-05', '1942-08-29');
INSERT INTO public.military_service VALUES (49, 49, 11, '1942-08-05', '1943-02-10');
INSERT INTO public.military_service VALUES (50, 50, 11, '1942-08-10', '1943-04-01');
INSERT INTO public.military_service VALUES (51, 51, 12, '1941-10-15', '1942-03-19');
INSERT INTO public.military_service VALUES (52, 52, 3, '1943-01-25', '1945-05-09');
INSERT INTO public.military_service VALUES (53, 53, 3, '1943-01-25', '1944-10-10');
INSERT INTO public.military_service VALUES (54, 54, 16, '1943-04-20', '1944-12-15');
INSERT INTO public.military_service VALUES (55, 55, 4, '1943-03-18', '1945-05-09');
INSERT INTO public.military_service VALUES (56, 56, 4, '1943-03-20', '1945-05-09');
INSERT INTO public.military_service VALUES (57, 57, 5, '1942-08-10', '1945-05-09');
INSERT INTO public.military_service VALUES (58, 58, 5, '1942-08-15', '1944-07-01');
INSERT INTO public.military_service VALUES (59, 59, 7, '1941-09-10', '1944-01-30');
INSERT INTO public.military_service VALUES (60, 60, 8, '1943-04-20', '1945-05-09');
INSERT INTO public.military_service VALUES (61, 61, 8, '1943-04-25', '1945-05-09');
INSERT INTO public.military_service VALUES (62, 62, 10, '1944-01-15', '1945-05-09');
INSERT INTO public.military_service VALUES (63, 63, 13, '1942-09-05', '1945-05-09');
INSERT INTO public.military_service VALUES (64, 64, 13, '1942-09-10', '1945-05-09');
INSERT INTO public.military_service VALUES (65, 65, 14, '1941-12-10', '1942-03-25');
INSERT INTO public.military_service VALUES (66, 66, 15, '1941-07-05', '1945-05-09');
INSERT INTO public.military_service VALUES (67, 67, 20, '1943-06-10', '1945-05-09');
INSERT INTO public.military_service VALUES (68, 68, 21, '1942-09-05', '1945-05-09');
INSERT INTO public.military_service VALUES (69, 69, 23, '1943-05-20', '1945-05-09');
INSERT INTO public.military_service VALUES (70, 70, 25, '1942-02-10', '1945-05-09');
INSERT INTO public.military_service VALUES (71, 71, 29, '1943-04-25', '1945-05-09');
INSERT INTO public.military_service VALUES (72, 72, 31, '1942-03-10', '1945-05-09');
INSERT INTO public.military_service VALUES (73, 73, 31, '1942-03-15', '1945-05-09');


--
-- Data for Name: military_unit; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.military_unit VALUES (1, '316-я стрелковая дивизия', 'пехота', 'Москва', '1941-07-15', 85.5);
INSERT INTO public.military_unit VALUES (2, '62-я армия', 'общевойсковая', 'Сталинград', '1942-05-01', 92.3);
INSERT INTO public.military_unit VALUES (3, '1-я гвардейская танковая армия', 'танковые войска', 'Курск', '1943-01-20', 95.0);
INSERT INTO public.military_unit VALUES (4, '150-я стрелковая дивизия', 'пехота', 'Берлин', '1943-03-12', 97.8);
INSERT INTO public.military_unit VALUES (5, '16-я воздушная армия', 'авиация', 'Курск', '1942-08-01', 88.9);
INSERT INTO public.military_unit VALUES (6, '7-я гвардейская миномётная дивизия', 'реактивная артиллерия', 'Москва', '1941-10-05', 90.5);
INSERT INTO public.military_unit VALUES (7, '2-я ударная армия', 'общевойсковая', 'Ленинград', '1941-09-01', 75.2);
INSERT INTO public.military_unit VALUES (9, '3-я воздушная армия', 'авиация', 'Орёл', '1942-07-20', 85.0);
INSERT INTO public.military_unit VALUES (10, '106-я стрелковая дивизия', 'пехота', 'Кёнигсберг', '1944-01-10', 89.3);
INSERT INTO public.military_unit VALUES (11, '14-я отдельная штрафная рота', 'пехота', 'Ржев', '1942-08-01', 65.8);
INSERT INTO public.military_unit VALUES (12, '1-я морская бригада', 'морская пехота', 'Севастополь', '1941-10-10', 82.4);
INSERT INTO public.military_unit VALUES (13, 'Отдельная медико-санитарная рота', 'медицинская', 'Сталинград', '1942-09-01', 91.7);
INSERT INTO public.military_unit VALUES (14, '88-й отдельный лыжный батальон', 'лыжные войска', 'Ленинград', '1941-12-01', 73.9);
INSERT INTO public.military_unit VALUES (15, '101-й полк НКВД', 'спецназ', 'Москва', '1941-06-25', 96.2);
INSERT INTO public.military_unit VALUES (16, '369-й отдельный батальон морской пехоты', 'морская пехота', 'Керчь', '1943-04-15', 88.9);
INSERT INTO public.military_unit VALUES (19, '28-я дивизия народного ополчения', 'пехота', 'Ленинград', '1941-07-10', 69.8);
INSERT INTO public.military_unit VALUES (20, 'Отдельный отряд собак-истребителей танков', 'спецназ', 'Курск', '1943-06-01', 82.4);
INSERT INTO public.military_unit VALUES (21, '37-й гвардейский миномётный полк', 'реактивная артиллерия', 'Сталинград', '1942-09-01', 96.5);
INSERT INTO public.military_unit VALUES (22, 'Отдельный батальон связи №45', 'связисты', 'Москва', '1941-10-15', 85.2);
INSERT INTO public.military_unit VALUES (23, '225-й отдельный инженерный батальон', 'инженерные войска', 'Курск', '1943-05-10', 89.7);
INSERT INTO public.military_unit VALUES (25, '101-й учебный полк', 'резерв', 'Новосибирск', '1942-02-01', 68.3);
INSERT INTO public.military_unit VALUES (26, '64-я стрелковая дивизия', 'пехота', 'Сталинград', '1942-07-01', 92.4);
INSERT INTO public.military_unit VALUES (28, '46-й гвардейский ночной бомбардировочный полк', 'авиация', 'Краснодар', '1942-05-10', 96.7);
INSERT INTO public.military_unit VALUES (29, '101-й инженерно-сапёрный батальон', 'инженерные войска', 'Курск', '1943-04-20', 89.5);
INSERT INTO public.military_unit VALUES (30, 'Отдельный отряд собак-миноискателей', 'спецназ', 'Ленинград', '1943-08-01', 81.3);
INSERT INTO public.military_unit VALUES (17, '1-й отдельный чехословацкий батальон', 'пехота', 'Харьков', '1942-01-30', 85.0);
INSERT INTO public.military_unit VALUES (8, '8-я гвардейская армия', 'общевойсковая', 'Берлин', '1943-04-12', 98.5);
INSERT INTO public.military_unit VALUES (18, '586-й женский истребительный авиаполк', 'авиация', 'Сталинград', '1942-05-20', 94.1);
INSERT INTO public.military_unit VALUES (31, '95-я запасная стрелковая бригада', 'резерв', 'Саратов', '1942-03-01', NULL);


--
-- Data for Name: schema_migrations; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.schema_migrations VALUES (1, '001_equipment_audit.sql', '2026-10-13 07:17:08.016423+00');
INSERT INTO public.schema_migrations VALUES (2, '002_battle_military_unit.sql', '2026-10-31 17:29:38.335855+00');
INSERT INTO public.schema_migrations VALUES (3, '003_military_service_id_seq.sql', '2026-11-23 14:55:40.392123+00');
INSERT INTO public.schema_migrations VALUES (4, '004_qa_data_hygiene.sql', '2027-01-01 17:13:49.034347+00');
INSERT INTO public.schema_migrations VALUES (5, '005_hidden_test_schema.sql', '2027-01-01 17:15:54.032916+00');


--
-- Data for Name: soldier; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.soldier VALUES (1, 'Иванов Алексей Петрович', 1923, 'мужской', 'рядовой', 'пехота', 'Москва', 'жив', '1941-08-01', 'стрелок');
INSERT INTO public.soldier VALUES (2, 'Смирнова Анна Васильевна', 1925, 'женский', 'старшина медицинской службы', 'медицинская служба', 'Ленинград', 'ранен', '1942-01-15', 'медсестра');
INSERT INTO public.soldier VALUES (3, 'Петров Дмитрий Иванович', 1918, 'мужской', 'сержант', 'артиллерия', 'Сталинград', 'убит', '1941-10-10', 'артиллерист');
INSERT INTO public.soldier VALUES (4, 'Козлов Николай Семёнович', 1920, 'мужской', 'лейтенант', 'танковые войска', 'Харьков', 'убит', '1941-09-10', 'танкист');
INSERT INTO public.soldier VALUES (5, 'Фёдорова Мария Ивановна', 1922, 'женский', 'ефрейтор', 'медицинская служба', 'Саратов', 'пропал без вести', '1942-01-20', 'санитар');
INSERT INTO public.soldier VALUES (6, 'Жуков Андрей Григорьевич', 1915, 'мужской', 'капитан', 'авиация', 'Минск', 'жив', '1941-06-22', 'лётчик');
INSERT INTO public.soldier VALUES (7, 'Павлов Яков Фёдорович', 1917, 'мужской', 'сержант', 'пехота', 'Сталинград', 'жив', '1942-09-01', 'стрелок');
INSERT INTO public.soldier VALUES (8, 'Зайцева Людмила Михайловна', 1924, 'женский', 'младший сержант', 'пехота', 'Ленинград', 'ранен', '1943-01-15', 'снайпер');
INSERT INTO public.soldier VALUES (9, 'Громов Михаил Сергеевич', 1919, 'мужской', 'старшина', 'инженерные войска', 'Свердловск', 'жив', '1942-03-12', 'сапёр');
INSERT INTO public.soldier VALUES (10, 'Орлова Вера Павловна', 1921, 'женский', 'младший сержант', 'связисты', 'Куйбышев', 'ранен', '1943-07-01', 'радист');
INSERT INTO public.soldier VALUES (11, 'Новиков Александр Иванович', 1924, 'мужской', 'ефрейтор', 'кавалерия', 'Ростов-на-Дону', 'убит', '1944-08-20', 'кавалерист');
INSERT INTO public.soldier VALUES (12, 'Васнецова Татьяна Дмитриевна', 1923, 'женский', 'сержант', 'разведка', 'Смоленск', 'пропал без вести', '1943-11-02', 'разведчик');
INSERT INTO public.soldier VALUES (13, 'Кузнецов Пётр Васильевич', 1916, 'мужской', 'майор', 'НКВД', 'Мурманск', 'жив', '1941-10-01', 'командир подразделения');
INSERT INTO public.soldier VALUES (14, 'Белов Алексей Николаевич', 1925, 'мужской', 'рядовой', 'морская пехота', 'Севастополь', 'убит', '1941-10-15', 'морской пехотинец');
INSERT INTO public.soldier VALUES (15, 'Соколова Ольга Ивановна', 1920, 'женский', 'капитан медицинской службы', 'медицинская служба', 'Саратов', 'жив', '1942-06-15', 'хирург');
INSERT INTO public.soldier VALUES (16, 'Морозов Иван Кузьмич', 1914, 'мужской', 'полковник', 'артиллерия', 'Тула', 'жив', '1941-07-01', 'артиллерист');
INSERT INTO public.soldier VALUES (17, 'Волкова Елена Сергеевна', 1926, 'женский', 'ефрейтор', 'ПВО', 'Горький', 'ранен', '1943-09-15', 'зенитчик');
INSERT INTO public.soldier VALUES (18, 'Ткаченко Григорий Петрович', 1924, 'мужской', 'рядовой', 'пехота', 'Саратов', 'убит', '1942-09-05', 'стрелок');
INSERT INTO public.soldier VALUES (19, 'Беляев Павел Дмитриевич', 1912, 'мужской', 'подполковник', 'кавалерия', 'Куйбышев', 'жив', '1941-08-30', 'кавалерист');
INSERT INTO public.soldier VALUES (20, 'Семёнова Валентина Михайловна', 1920, 'женский', 'ефрейтор', 'связисты', 'Омск', 'пропал без вести', '1942-11-11', 'связист');
INSERT INTO public.soldier VALUES (21, 'Ковалёв Сергей Николаевич', 1925, 'мужской', 'лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-02-01', 'танкист');
INSERT INTO public.soldier VALUES (22, 'Мельникова Галина Ивановна', 1924, 'женский', 'старший сержант', 'пехота', 'Сталинград', 'ранен', '1942-09-15', 'снайпер');
INSERT INTO public.soldier VALUES (23, 'Фёдоров Игорь Васильевич', 1913, 'мужской', 'полковник', 'авиация', 'Казань', 'убит', '1941-12-05', 'лётчик');
INSERT INTO public.soldier VALUES (24, 'Горбачёв Алексей Дмитриевич', 1926, 'мужской', 'рядовой', 'пехота', 'Воронеж', 'пропал без вести', '1943-07-22', 'стрелок');
INSERT INTO public.soldier VALUES (25, 'Сидорова Екатерина Петровна', 1921, 'женский', 'сержант', 'связисты', 'Горький', 'жив', '1944-01-10', 'радист');
INSERT INTO public.soldier VALUES (26, 'Смирнов Василий Иванович', 1911, 'мужской', 'генерал-майор', 'артиллерия', 'Киев', 'убит', '1941-09-01', 'артиллерист');
INSERT INTO public.soldier VALUES (27, 'Крылова Надежда Фёдоровна', 1925, 'женский', 'рядовой', 'медицинская служба', 'Челябинск', 'жив', '1943-04-12', 'санитар');
INSERT INTO public.soldier VALUES (28, 'Орлов Денис Сергеевич', 1924, 'мужской', 'рядовой', 'пехота', 'Горький', 'пропал без вести', '1943-06-01', 'стрелок');
INSERT INTO public.soldier VALUES (29, 'Жукова Елена Викторовна', 1923, 'женский', 'младший сержант', 'связисты', 'Горький', 'ранен', '1942-11-07', 'радист');
INSERT INTO public.soldier VALUES (30, 'Гришин Алексей Петрович', 1918, 'мужской', 'капитан', 'инженерные войска', 'Харьков', 'жив', '1941-07-01', 'инженер');
INSERT INTO public.soldier VALUES (31, 'Ткаченко Иван Григорьевич', 1920, 'мужской', 'старший сержант', 'танковые войска', 'Харьков', 'жив', '1941-08-15', 'танкист');
INSERT INTO public.soldier VALUES (32, 'Воронцова Лидия Павловна', 1924, 'женский', 'сержант', 'пехота', 'Ленинград', 'убит', '1943-01-20', 'снайпер');
INSERT INTO public.soldier VALUES (33, 'Жуковский Виктор Михайлович', 1915, 'мужской', 'полковник', 'артиллерия', 'Киев', 'пропал без вести', '1941-09-01', 'артиллерист');
INSERT INTO public.soldier VALUES (34, 'Морозова Анна Сергеевна', 1922, 'женский', 'ефрейтор', 'связисты', 'Ташкент', 'ранен', '1942-07-10', 'радист');
INSERT INTO public.soldier VALUES (35, 'Кузнецов Артём Игоревич', 1926, 'мужской', 'рядовой', 'пехота', 'Сталинград', 'жив', '1943-02-01', 'стрелок');
INSERT INTO public.soldier VALUES (36, 'Соколовская Надежда Викторовна', 1923, 'женский', 'майор медицинской службы', 'медицинская служба', 'Москва', 'жив', '1941-10-15', 'хирург');
INSERT INTO public.soldier VALUES (37, 'Белов Дмитрий Николаевич', 1917, 'мужской', 'капитан', 'инженерные войска', 'Новосибирск', 'убит', '1942-05-20', 'инженер');
INSERT INTO public.soldier VALUES (38, 'Громова Екатерина Ивановна', 1925, 'женский', 'младший сержант', 'ПВО', 'Горький', 'жив', '1943-03-01', 'зенитчик');
INSERT INTO public.soldier VALUES (39, 'Фролов Павел Сергеевич', 1923, 'мужской', 'рядовой', 'морская пехота', 'Севастополь', 'пропал без вести', '1941-10-18', 'морской пехотинец');
INSERT INTO public.soldier VALUES (40, 'Ковалёва Ольга Дмитриевна', 1921, 'женский', 'сержант', 'разведка', 'Ташкент', 'ранен', '1942-09-05', 'разведчик');
INSERT INTO public.soldier VALUES (41, 'Иванова Светлана Николаевна', 1923, 'женский', 'младший лейтенант', 'авиация', 'Москва', 'жив', '1942-05-01', 'лётчик');
INSERT INTO public.soldier VALUES (42, 'Иванов Сергей Викторович', 1920, 'мужской', 'старший сержант', 'танковые войска', 'Свердловск', 'убит', '1942-01-10', 'танкист');
INSERT INTO public.soldier VALUES (43, 'Ивановский Виктор Олегович', 1921, 'мужской', 'лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-01-10', 'танкист');
INSERT INTO public.soldier VALUES (44, 'Литвяк Лидия Владимировна', 1921, 'женский', 'младший лейтенант', 'авиация', 'Москва', 'убит', '1942-05-22', 'лётчик');
INSERT INTO public.soldier VALUES (45, 'Буданова Екатерина Васильевна', 1916, 'женский', 'старший лейтенант', 'авиация', 'Саратов', 'ранен', '1942-05-22', 'лётчик');
INSERT INTO public.soldier VALUES (46, 'Никулина Евдокия Андреевна', 1917, 'женский', 'гвардии капитан', 'авиация', 'Куйбышев', 'жив', '1942-05-12', 'лётчик');
INSERT INTO public.soldier VALUES (47, 'Распопова Нина Максимовна', 1913, 'женский', 'лейтенант', 'авиация', 'Омск', 'ранен', '1942-05-12', 'лётчик');
INSERT INTO public.soldier VALUES (48, 'Сидоров Василий Павлович', 1919, 'мужской', 'рядовой', 'пехота', 'Горький', 'убит', '1942-08-02', 'стрелок');
INSERT INTO public.soldier VALUES (49, 'Крылов Андрей Фёдорович', 1922, 'мужской', 'ефрейтор', 'инженерные войска', 'Тула', 'ранен', '1942-08-02', 'сапёр');
INSERT INTO public.soldier VALUES (50, 'Захаров Илья Константинович', 1921, 'мужской', 'младший сержант', 'пехота', 'Саратов', 'жив', '1942-08-05', 'стрелок');
INSERT INTO public.soldier VALUES (51, 'Борисов Фёдор Петрович', 1919, 'мужской', 'старшина', 'морская пехота', 'Сталинград', 'убит', '1941-10-12', 'морской пехотинец');
INSERT INTO public.soldier VALUES (52, 'Сорокин Владимир Иванович', 1921, 'мужской', 'старший лейтенант', 'танковые войска', 'Челябинск', 'жив', '1943-01-22', 'танкист');
INSERT INTO public.soldier VALUES (53, 'Михайлов Олег Сергеевич', 1922, 'мужской', 'сержант', 'танковые войска', 'Свердловск', 'ранен', '1943-01-22', 'механик-водитель');
INSERT INTO public.soldier VALUES (54, 'Егоров Павел Николаевич', 1920, 'мужской', 'сержант', 'морская пехота', 'Краснодар', 'жив', '1943-04-16', 'морской пехотинец');
INSERT INTO public.soldier VALUES (55, 'Денисов Максим Игоревич', 1923, 'мужской', 'рядовой', 'пехота', 'Москва', 'жив', '1943-03-14', 'стрелок');
INSERT INTO public.soldier VALUES (56, 'Алексеева Наталья Петровна', 1924, 'женский', 'младший сержант', 'пехота', 'Ленинград', 'жив', '1943-03-18', 'снайпер');
INSERT INTO public.soldier VALUES (57, 'Комаров Дмитрий Алексеевич', 1918, 'мужской', 'капитан', 'авиация', 'Казань', 'жив', '1942-08-05', 'лётчик');
INSERT INTO public.soldier VALUES (58, 'Фомин Виктор Степанович', 1920, 'мужской', 'лейтенант', 'авиация', 'Куйбышев', 'ранен', '1942-08-10', 'штурман');
INSERT INTO public.soldier VALUES (59, 'Гусев Николай Васильевич', 1919, 'мужской', 'сержант', 'пехота', 'Ленинград', 'жив', '1941-09-05', 'стрелок');
INSERT INTO public.soldier VALUES (60, 'Попов Игорь Дмитриевич', 1921, 'мужской', 'старший лейтенант', 'пехота', 'Сталинград', 'жив', '1943-04-15', 'командир роты');
INSERT INTO public.soldier VALUES (61, 'Тихонова Анна Григорьевна', 1923, 'женский', 'рядовой', 'медицинская служба', 'Воронеж', 'жив', '1943-04-20', 'санитар');
INSERT INTO public.soldier VALUES (62, 'Романов Алексей Семёнович', 1922, 'мужской', 'сержант', 'пехота', 'Омск', 'жив', '1944-01-12', 'стрелок');
INSERT INTO public.soldier VALUES (63, 'Киселёва Вера Николаевна', 1924, 'женский', 'ефрейтор', 'медицинская служба', 'Саратов', 'жив', '1942-09-02', 'медсестра');
INSERT INTO public.soldier VALUES (64, 'Медведева Ирина Павловна', 1923, 'женский', 'старшина', 'медицинская служба', 'Казань', 'жив', '1942-09-05', 'санинструктор');
INSERT INTO public.soldier VALUES (65, 'Карпов Степан Ильич', 1920, 'мужской', 'сержант', 'разведка', 'Свердловск', 'убит', '1941-12-05', 'разведчик');
INSERT INTO public.soldier VALUES (66, 'Лебедев Константин Петрович', 1919, 'мужской', 'лейтенант', 'НКВД', 'Москва', 'жив', '1941-07-01', 'стрелок');
INSERT INTO public.soldier VALUES (67, 'Марков Евгений Андреевич', 1921, 'мужской', 'ефрейтор', 'пехота', 'Курск', 'жив', '1943-06-05', 'вожатый-кинолог');
INSERT INTO public.soldier VALUES (68, 'Куликов Сергей Иванович', 1919, 'мужской', 'старший сержант', 'артиллерия', 'Сталинград', 'жив', '1942-09-02', 'артиллерист');
INSERT INTO public.soldier VALUES (69, 'Савельев Роман Олегович', 1922, 'мужской', 'рядовой', 'инженерные войска', 'Горький', 'жив', '1943-05-15', 'сапёр');
INSERT INTO public.soldier VALUES (70, 'Давыдов Юрий Михайлович', 1923, 'мужской', 'младший сержант', 'пехота', 'Новосибирск', 'жив', '1942-02-05', 'инструктор');
INSERT INTO public.soldier VALUES (71, 'Антонов Глеб Викторович', 1921, 'мужской', 'сержант', 'инженерные войска', 'Челябинск', 'жив', '1943-04-22', 'сапёр');
INSERT INTO public.soldier VALUES (72, 'Власов Артём Сергеевич', 1924, 'мужской', 'рядовой', 'пехота', 'Саратов', 'жив', '1942-03-05', 'стрелок');
INSERT INTO public.soldier VALUES (73, 'Ершова Мария Алексеевна', 1923, 'женский', 'ефрейтор', 'связисты', 'Саратов', 'жив', '1942-03-10', 'связист');


--
-- Data for Name: soldier_medal; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.soldier_medal VALUES (7, 1, '1943-02-05');
INSERT INTO public.soldier_medal VALUES (8, 3, '1943-05-20');
INSERT INTO public.soldier_medal VALUES (6, 2, '1942-11-07');
INSERT INTO public.soldier_medal VALUES (9, 4, '1943-09-01');
INSERT INTO public.soldier_medal VALUES (10, 7, '1944-02-15');
INSERT INTO public.soldier_medal VALUES (11, 2, '1944-09-05');
INSERT INTO public.soldier_medal VALUES (12, 8, '1944-07-20');
INSERT INTO public.soldier_medal VALUES (13, 1, '1945-01-10');
INSERT INTO public.soldier_medal VALUES (15, 5, '1944-05-05');
INSERT INTO public.soldier_medal VALUES (1, 3, '1942-08-14');
INSERT INTO public.soldier_medal VALUES (2, 4, '1943-03-22');
INSERT INTO public.soldier_medal VALUES (3, 3, '1942-09-15');
INSERT INTO public.soldier_medal VALUES (14, 3, '1942-05-10');
INSERT INTO public.soldier_medal VALUES (1, 2, '1943-05-10');
INSERT INTO public.soldier_medal VALUES (1, 5, '1944-05-15');
INSERT INTO public.soldier_medal VALUES (16, 2, '1943-02-20');
INSERT INTO public.soldier_medal VALUES (16, 3, '1942-12-01');
INSERT INTO public.soldier_medal VALUES (42, 3, '1942-01-25');
INSERT INTO public.soldier_medal VALUES (2, 6, '1943-01-10');
INSERT INTO public.soldier_medal VALUES (7, 6, '1943-01-28');
INSERT INTO public.soldier_medal VALUES (4, 2, '1943-08-25');
INSERT INTO public.soldier_medal VALUES (13, 3, '1943-09-10');
INSERT INTO public.soldier_medal VALUES (13, 4, '1944-03-15');
INSERT INTO public.soldier_medal VALUES (4, 3, '1943-09-15');
INSERT INTO public.soldier_medal VALUES (6, 4, '1943-08-30');
INSERT INTO public.soldier_medal VALUES (15, 2, '1943-10-05');


--
-- Name: equipment_audit_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.equipment_audit_id_seq', 64, true);


--
-- Name: military_service_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.military_service_id_seq', 74, false);


--
-- Name: schema_migrations_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.schema_migrations_id_seq', 5, true);


--
-- Name: battle_enemy_unit battle_enemy_unit_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.battle_enemy_unit
    ADD CONSTRAINT battle_enemy_unit_pkey PRIMARY KEY (battle_id, enemy_unit_id);


--
-- Name: battle_military_unit battle_military_unit_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.battle_military_unit
    ADD CONSTRAINT battle_military_unit_pkey PRIMARY KEY (battle_id, unit_id);


--
-- Name: battle battle_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.battle
    ADD CONSTRAINT battle_pkey PRIMARY KEY (id);


--
-- Name: enemy_unit enemy_unit_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.enemy_unit
    ADD CONSTRAINT enemy_unit_pkey PRIMARY KEY (id);


--
-- Name: equipment_assignment equipment_assignment_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.equipment_assignment
    ADD CONSTRAINT equipment_assignment_pkey PRIMARY KEY (id);


--
-- Name: equipment equipment_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.equipment
    ADD CONSTRAINT equipment_pkey PRIMARY KEY (id);


--
-- Name: medal medal_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.medal
    ADD CONSTRAINT medal_pkey PRIMARY KEY (id);


--
-- Name: military_service military_service_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.military_service
    ADD CONSTRAINT military_service_pkey PRIMARY KEY (id);


--
-- Name: military_unit military_unit_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.military_unit
    ADD CONSTRAINT military_unit_pkey PRIMARY KEY (id);


--
-- Name: soldier_medal soldier_medal_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.soldier_medal
    ADD CONSTRAINT soldier_medal_pkey PRIMARY KEY (soldier_id, medal_id);


--
-- Name: soldier soldier_pkey; Type: CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.soldier
    ADD CONSTRAINT soldier_pkey PRIMARY KEY (id);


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
-- Name: battle_start_date_end_date_idx; Type: INDEX; Schema: game_hidden; Owner: postgres
--

CREATE INDEX battle_start_date_end_date_idx ON game_hidden.battle USING btree (start_date, end_date);


--
-- Name: enemy_unit_commander_idx; Type: INDEX; Schema: game_hidden; Owner: postgres
--

CREATE INDEX enemy_unit_commander_idx ON game_hidden.enemy_unit USING hash (commander);


--
-- Name: enemy_unit_destruction_date_idx; Type: INDEX; Schema: game_hidden; Owner: postgres
--

CREATE INDEX enemy_unit_destruction_date_idx ON game_hidden.enemy_unit USING btree (destruction_date);


--
-- Name: enemy_unit_location_idx; Type: INDEX; Schema: game_hidden; Owner: postgres
--

CREATE INDEX enemy_unit_location_idx ON game_hidden.enemy_unit USING btree (location);


--
-- Name: enemy_unit_unit_type_idx; Type: INDEX; Schema: game_hidden; Owner: postgres
--

CREATE INDEX enemy_unit_unit_type_idx ON game_hidden.enemy_unit USING btree (unit_type);


--
-- Name: soldier_full_name_idx; Type: INDEX; Schema: game_hidden; Owner: postgres
--

CREATE INDEX soldier_full_name_idx ON game_hidden.soldier USING btree (full_name);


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
-- Name: battle_enemy_unit gh_beu_battle_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.battle_enemy_unit
    ADD CONSTRAINT gh_beu_battle_fkey FOREIGN KEY (battle_id) REFERENCES game_hidden.battle(id);


--
-- Name: battle_enemy_unit gh_beu_enemy_unit_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.battle_enemy_unit
    ADD CONSTRAINT gh_beu_enemy_unit_fkey FOREIGN KEY (enemy_unit_id) REFERENCES game_hidden.enemy_unit(id);


--
-- Name: battle_military_unit gh_bmu_battle_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.battle_military_unit
    ADD CONSTRAINT gh_bmu_battle_fkey FOREIGN KEY (battle_id) REFERENCES game_hidden.battle(id) ON DELETE CASCADE;


--
-- Name: battle_military_unit gh_bmu_unit_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.battle_military_unit
    ADD CONSTRAINT gh_bmu_unit_fkey FOREIGN KEY (unit_id) REFERENCES game_hidden.military_unit(id) ON DELETE CASCADE;


--
-- Name: equipment_assignment gh_ea_equipment_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.equipment_assignment
    ADD CONSTRAINT gh_ea_equipment_fkey FOREIGN KEY (equipment_id) REFERENCES game_hidden.equipment(id);


--
-- Name: equipment_assignment gh_ea_soldier_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.equipment_assignment
    ADD CONSTRAINT gh_ea_soldier_fkey FOREIGN KEY (soldier_id) REFERENCES game_hidden.soldier(id);


--
-- Name: equipment gh_eq_unit_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.equipment
    ADD CONSTRAINT gh_eq_unit_fkey FOREIGN KEY (unit_id) REFERENCES game_hidden.military_unit(id);


--
-- Name: military_service gh_ms_soldier_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.military_service
    ADD CONSTRAINT gh_ms_soldier_fkey FOREIGN KEY (soldier_id) REFERENCES game_hidden.soldier(id);


--
-- Name: military_service gh_ms_unit_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.military_service
    ADD CONSTRAINT gh_ms_unit_fkey FOREIGN KEY (unit_id) REFERENCES game_hidden.military_unit(id);


--
-- Name: soldier_medal gh_sm_medal_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.soldier_medal
    ADD CONSTRAINT gh_sm_medal_fkey FOREIGN KEY (medal_id) REFERENCES game_hidden.medal(id);


--
-- Name: soldier_medal gh_sm_soldier_fkey; Type: FK CONSTRAINT; Schema: game_hidden; Owner: postgres
--

ALTER TABLE ONLY game_hidden.soldier_medal
    ADD CONSTRAINT gh_sm_soldier_fkey FOREIGN KEY (soldier_id) REFERENCES game_hidden.soldier(id);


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
-- Name: SCHEMA game_hidden; Type: ACL; Schema: -; Owner: postgres
--

GRANT USAGE ON SCHEMA game_hidden TO sql_runner;


--
-- Name: SCHEMA public; Type: ACL; Schema: -; Owner: pg_database_owner
--

GRANT ALL ON SCHEMA public TO sql_runner;


--
-- Name: TABLE battle; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.battle TO sql_runner;


--
-- Name: TABLE battle_enemy_unit; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.battle_enemy_unit TO sql_runner;


--
-- Name: TABLE battle_military_unit; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.battle_military_unit TO sql_runner;


--
-- Name: TABLE enemy_unit; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.enemy_unit TO sql_runner;


--
-- Name: TABLE equipment; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.equipment TO sql_runner;


--
-- Name: TABLE equipment_assignment; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.equipment_assignment TO sql_runner;


--
-- Name: TABLE medal; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.medal TO sql_runner;


--
-- Name: TABLE military_service; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.military_service TO sql_runner;


--
-- Name: SEQUENCE military_service_id_seq; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON SEQUENCE public.military_service_id_seq TO sql_runner;


--
-- Name: TABLE military_service; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.military_service TO sql_runner;


--
-- Name: TABLE military_unit; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.military_unit TO sql_runner;


--
-- Name: TABLE soldier; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.soldier TO sql_runner;


--
-- Name: TABLE soldier_medal; Type: ACL; Schema: game_hidden; Owner: postgres
--

GRANT SELECT ON TABLE game_hidden.soldier_medal TO sql_runner;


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
-- Name: TABLE medal; Type: ACL; Schema: public; Owner: postgres
--

GRANT ALL ON TABLE public.medal TO sql_runner;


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


----------------------------------------------------------------------------------
-- div: deljenje "cifru-po-cifru" sa vracanjem ostatka (restoring division)
--
-- quotient = floor(dividend / divisor), uz pretpostavku dividend < divisor * 2^G_QUOT_BW.
-- Ako je divisor = 0, kolicnik su sve jedinice.
--
-- Interfejs (entity) je zadat i ne sme se menjati. Potrebno je napisati dve
-- arhitekture: Behavioral_div_seq i Behavioral_div_pipelined.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity div is
    generic (
        G_DIVIDEND_BW : natural := 32;
        G_DIVISOR_BW  : natural := 32;
        G_QUOT_BW     : natural := 32
    );
    port (
        clk       : in  std_logic;
        reset     : in  std_logic;
        dividend  : in  std_logic_vector(G_DIVIDEND_BW-1 downto 0);
        divisor   : in  std_logic_vector(G_DIVISOR_BW-1 downto 0);
        valid_in  : in  std_logic;
        quotient  : out std_logic_vector(G_QUOT_BW-1 downto 0);
        valid_out : out std_logic
    );
end div;

architecture Behavioral_div_seq of div is
    type states is (IDLE,Iteration);
    signal state_reg : states :=IDLE;
    
    signal r_reg: unsigned(G_DIVISOR_BW downto 0);--delimicni ostatak
    signal d_reg: unsigned(G_DIVISOR_BW-1 downto 0);--delilac
    signal n_reg: unsigned(G_QUOT_BW-1 downto 0);--preostale bitove deljenika
    signal q_reg: unsigned(G_QUOT_BW-1 downto 0);--kolicnik
    
    signal count : integer range 0 to G_QUOT_BW :=0;    
begin
    
    -- iterativna realizacija: jedna iteracija algoritma po taktu
    DIVISION: process(clk,valid_in)
        variable diff: unsigned(G_DIVISOR_BW downto 0);
    begin
        if rising_edge(clk) then
            if reset='1' then
                state_reg <=IDLE;
                r_reg <=(others =>'0');
                d_reg <=(others =>'0');
                n_reg <=(others =>'0');
                q_reg <=(others =>'0');
                count<=0;
                valid_out<='0';
            else
                valid_out<='0';
                case state_reg is
                    when IDLE =>
                        if valid_in = '1' then
                            n_reg <= resize(unsigned(dividend),G_QUOT_BW);
                            d_reg <= unsigned(divisor);
                            r_reg <=(others =>'0');
                            q_reg <= (others =>'0');
                            count<= G_QUOT_BW;
                            state_reg<=Iteration;
                        end if;
                    when Iteration  => 
                        diff:= (r_reg(G_DIVISOR_BW-1 downto 0) & n_reg(G_QUOT_BW-1)) - ('0' & d_reg);
                        if diff(G_DIVISOR_BW)='0' or d_reg=0 then
                            r_reg <= diff;
                            q_reg<=q_reg(G_QUOT_BW-2 downto 0) &'1';
                        else
                            r_reg <= r_reg(G_DIVISOR_BW-1 downto 0) & n_reg(G_QUOT_BW-1);
                            q_reg<=q_reg(G_QUOT_BW-2 downto 0) &'0';
                        end if; 
                        n_reg<=shift_left(n_reg,1);
                        count<=count-1;
                        if count = 1 then
                            valid_out <= '1';
                            state_reg <= IDLE;
                        end if;
                end case;
            end if;
        end if;
    end process DIVISION;
    quotient<=std_logic_vector(q_reg);
    
    
end Behavioral_div_seq;

architecture Behavioral_div_pipelined of div is

    type r_array is array (0 to G_QUOT_BW)
        of unsigned(G_DIVISOR_BW downto 0);
    type d_array is array (0 to G_QUOT_BW)
        of unsigned(G_DIVISOR_BW-1 downto 0);

    type nq_array is array (0 to G_QUOT_BW)
        of unsigned(G_QUOT_BW-1 downto 0);

    signal r_reg : r_array;
    signal d_reg : d_array;
    signal n_reg : nq_array;
    signal q_reg : nq_array;

    signal valid_reg : std_logic_vector(0 to G_QUOT_BW);
begin
    -- pajplajnovana realizacija: svaka iteracija je poseban stepen pajplajna
    DIVISION: process(clk)
    variable diff: unsigned(G_DIVISOR_BW downto 0);
    begin
        if rising_edge(clk) then
            if reset='1' then
                r_reg <=(others =>(others =>'0'));
                d_reg <=(others =>(others =>'0'));
                n_reg <=(others =>(others =>'0'));
                q_reg <=(others =>(others =>'0'));
                valid_reg <= (others=>'0');
            else
                n_reg(0) <= resize(unsigned(dividend), G_QUOT_BW);
                d_reg(0) <= unsigned(divisor);
                r_reg(0) <= (others => '0');
                q_reg(0) <= (others => '0');
                valid_reg(0) <= valid_in;
                for i in 0 to G_QUOT_BW-1 loop                    
                    diff:= (r_reg(i)(G_DIVISOR_BW-1 downto 0) & n_reg(i)(G_QUOT_BW-1)) - ('0' & d_reg(i));
                    if diff(G_DIVISOR_BW)='0' or d_reg(i)=0 then
                        r_reg(i+1) <= diff;
                        q_reg(i+1)<=q_reg(i)(G_QUOT_BW-2 downto 0) &'1';
                    else
                        r_reg(i+1) <= (r_reg(i)(G_DIVISOR_BW-1 downto 0) & n_reg(i)(G_QUOT_BW-1));
                        q_reg(i+1)<=q_reg(i)(G_QUOT_BW-2 downto 0) &'0';
                    end if; 
                    n_reg(i+1)<=shift_left(n_reg(i),1);
                    d_reg(i+1) <= d_reg(i);
                    valid_reg(i+1) <= valid_reg(i);
                end loop;
             end if;
        end if;
    end process DIVISION;
    
    valid_out <= valid_reg(G_QUOT_BW);
    quotient<= std_logic_vector(q_reg(G_QUOT_BW));
    
end Behavioral_div_pipelined;
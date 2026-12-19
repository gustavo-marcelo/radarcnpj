package ia.espalha.cnpj.consulta.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

/**
 * Estabelecimento filtrado como potencial cliente de gestão de eventos,
 * acompanhado de um score de prioridade (maior = mais propenso a contratar).
 */
public record ClientePotencialResponse(
        String cnpjBasico,
        String cnpjOrdem,
        String cnpjDv,
        String cnpjCompleto,
        String razaoSocial,
        String nomeFantasia,
        String uf,
        String municipio,
        String ddd1,
        String telefone1,
        String correioEletronico,
        String porte,
        BigDecimal capitalSocial,
        String identificadorMatrizFilial,
        String cnaeFiscalSecundaria,
        LocalDate dataInicioAtividade,
        String naturezaJuridica,
        Integer score
) {}

// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract CaraOuCoroa {

    address payable public proprietario;
    address payable public jogador;
    bytes32 public compromisso;
    uint256 public valorAposta;
    uint256 public prazoEntrada;
    uint256 public prazoRevelacao;

    enum Estado{
        AguardandoJogador,
        AguardandoResultado,
        Finalizado,
        Cancelado
    }
    Estado public estado;

    enum Escolha{
        Cara,
        Coroa
    }
    Escolha public escolhaJogador;

    mapping(address => uint256) public saldo;
    bool private bloqueado;

    event ApostaCriada(uint256 valor);
    event JogadorEntrou(address jogador, uint8 escolha);
    event Resultado(uint8 resultado, address vencedor);
    event Saque(address usuario, uint256 valor);

    modifier naoReentrante() {
        require(!bloqueado, "Reentrancia detectada");
        bloqueado = true;
        _;
        bloqueado = false;
    }

    constructor(bytes32 _compromisso) payable {
        require(msg.value > 0, "Aposta deve ser maior que zero");
        require(_compromisso != bytes32(0), "Compromisso invalido");

        proprietario = payable(msg.sender);
        compromisso = _compromisso;
        valorAposta = msg.value;

        prazoEntrada = block.timestamp + 1 days;

        emit ApostaCriada(msg.value);
    }

    function participar(Escolha escolha) external payable {
        require(estado == Estado.AguardandoJogador, "Aposta indisponivel");
        require(block.timestamp <= prazoEntrada, "Prazo encerrado");
        require(msg.sender != proprietario, "Proprietario nao pode jogar");
        require(msg.value == valorAposta, "Valor incorreto");

        jogador = payable(msg.sender);
        escolhaJogador = escolha;

        prazoRevelacao = block.timestamp + 1 days;
        estado = Estado.AguardandoResultado;

        emit JogadorEntrou(msg.sender, uint8(escolha));
    }

    function revelar(uint8 resultado, bytes32 nonce) external {
        require(msg.sender == proprietario, "Somente proprietario");
        require(estado == Estado.AguardandoResultado, "Aposta nao esta pronta");
        require(block.timestamp <= prazoRevelacao, "Prazo encerrado");
        require(resultado <= 1, "Resultado invalido");

        bytes32 hashCalculado = keccak256(abi.encode(block.chainid, proprietario, resultado, nonce));

        require(hashCalculado == compromisso, "Resultado nao corresponde ao compromisso");

        estado = Estado.Finalizado;

        address payable vencedor;

        if (resultado == uint8(escolhaJogador)) {
            vencedor = jogador;
        } else {
            vencedor = proprietario;
        }

        uint256 premio = valorAposta * 2;

        saldo[vencedor] += premio;

        emit Resultado(resultado, vencedor);
    }

    function reivindicarPorAtraso() external {
        require(estado == Estado.AguardandoResultado, "Aposta indisponivel");
        require(msg.sender == jogador, "Somente jogador");
        require(block.timestamp > prazoRevelacao, "Aguarde o prazo");

        estado = Estado.Finalizado;

        saldo[jogador] += valorAposta * 2;
    }

    function cancelar() external {
        require(msg.sender == proprietario, "Somente proprietario");
        require(estado == Estado.AguardandoJogador, "Aposta indisponivel");
        require(block.timestamp > prazoEntrada, "Aguarde o prazo");

        estado = Estado.Cancelado;

        saldo[proprietario] += valorAposta;
    }

    function sacar() external naoReentrante {
        uint256 valor = saldo[msg.sender];
        require(valor > 0, "Sem saldo disponivel");
        saldo[msg.sender] = 0;
        (bool sucesso, ) = payable(msg.sender).call{value: valor}("");
        require(sucesso, "Falha na transferencia");
        emit Saque(msg.sender, valor);
    }
}

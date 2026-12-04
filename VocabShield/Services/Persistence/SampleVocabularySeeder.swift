import Foundation
import SwiftData
#if canImport(UIKit)
import UIKit
#endif

/// Kho tra cứu IPA UK/US đã kiểm chứng cho ngữ cảnh nền và MainActor (`NSDataAsset` `"VerifiedIPALexicon"` + catalog từ điển).
/// Tuyệt đối không tự suy đoán phiên âm từ mặt chữ khi mục từ chưa có trong nguồn đối chiếu.
public enum VerifiedIPALexicon: Sendable {
    public static let curatedPOSCatalog: [String: SampleVocabularySeeder.VerifiedIPAEntry] = [
        "car|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kɑː/", us: "/kɑːr/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "house|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/haʊs/", us: "/haʊs/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "apple|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈæp.əl/", us: "/ˈæp.əl/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "water|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈwɔː.tər/", us: "/ˈwɔː.t̬ɚ/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "book|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/bʊk/", us: "/bʊk/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "book|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/bʊk/", us: "/bʊk/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "computer|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kəmˈpjuː.tər/", us: "/kəmˈpjuː.t̬ɚ/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "teacher|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈtiː.tʃər/", us: "/ˈtiː.tʃɚ/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "student|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈstjuː.dənt/", us: "/ˈstuː.dənt/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "hospital|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈhɒs.pɪ.təl/", us: "/ˈhɑː.spɪ.t̬əl/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "medicine|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈmed.ɪ.sən/", us: "/ˈmed.ɪ.sən/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "architect|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈɑː.kɪ.tekt/", us: "/ˈɑːr.kɪ.tekt/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "building|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈbɪl.dɪŋ/", us: "/ˈbɪl.dɪŋ/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "design|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/dɪˈzaɪn/", us: "/dɪˈzaɪn/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "design|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/dɪˈzaɪn/", us: "/dɪˈzaɪn/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "efficient|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪˈfɪʃ.ənt/", us: "/ɪˈfɪʃ.ənt/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "improve|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪmˈpruːv/", us: "/ɪmˈpruːv/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "achieve|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/əˈtʃiːv/", us: "/əˈtʃiːv/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "opportunity|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌɒp.əˈtʃuː.nə.ti/", us: "/ˌɑː.pɚˈtuː.nə.t̬i/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "travel|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈtræv.əl/", us: "/ˈtræv.əl/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "journey|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈdʒɜː.ni/", us: "/ˈdʒɜːr.ni/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "hairdryer|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈheəˌdraɪ.ər/", us: "/ˈherˌdraɪ.ɚ/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "conversation|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌkɒn.vəˈseɪ.ʃən/", us: "/ˌkɑːn.vɚˈseɪ.ʃən/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "express|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪkˈspres/", us: "/ɪkˈspres/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "clarify|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈklær.ɪ.faɪ/", us: "/ˈkler.ə.faɪ/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "negotiate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/nɪˈɡəʊ.ʃi.eɪt/", us: "/nɪˈɡoʊ.ʃi.eɪt/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "revenue|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈrev.ən.juː/", us: "/ˈrev.ə.nuː/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "strategy|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈstræt.ə.dʒi/", us: "/ˈstræt̬.ə.dʒi/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "sustainable|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/səˈsteɪ.nə.bəl/", us: "/səˈsteɪ.nə.bəl/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "significant|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/sɪɡˈnɪf.ɪ.kənt/", us: "/sɪɡˈnɪf.ɪ.kənt/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "perspective|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/pəˈspek.tɪv/", us: "/pɚˈspek.tɪv/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "furniture|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈfɜː.nɪ.tʃər/", us: "/ˈfɜːr.nɪ.tʃɚ/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "algorithm|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈæl.ɡə.rɪð.əm/", us: "/ˈæl.ɡə.rɪð.əm/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "database|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈdeɪ.tə.beɪs/", us: "/ˈdeɪ.t̬ə.beɪs/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "symptom|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈsɪmp.təm/", us: "/ˈsɪmp.təm/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "nutrition|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/njuːˈtrɪʃ.ən/", us: "/nuːˈtrɪʃ.ən/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "analyze|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈæn.əl.aɪz/", us: "/ˈæn.ə.laɪz/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "hypothesis|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/haɪˈpɒθ.ə.sɪs/", us: "/haɪˈpɑː.θə.sɪs/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "criterion|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kraɪˈtɪə.ri.ən/", us: "/kraɪˈtɪr.i.ən/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "deadline|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈded.laɪn/", us: "/ˈded.laɪn/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "invoice|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈɪn.vɔɪs/", us: "/ˈɪn.vɔɪs/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "agenda|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/əˈdʒen.də/", us: "/əˈdʒen.də/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "avoid|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/əˈvɔɪd/", us: "/əˈvɔɪd/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "reliable|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/rɪˈlaɪ.ə.bəl/", us: "/rɪˈlaɪ.ə.bəl/", source: "BuiltIn Curated Lexicon (UK/US)"),
        "hello|interjection": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/həˈləʊ/", us: "/həˈloʊ/", source: "BuiltIn Curated Lexicon (UK/US)"),
        // MARK: - V56.0 Curated Heteronyms & POS-Specific Oxford/Cambridge UK/US Entries
        "wound|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/wuːnd/", us: "/wuːnd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "wound|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/wuːnd/", us: "/wuːnd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "record|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈrek.ɔːd/", us: "/ˈrek.ɚd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "record|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/rɪˈkɔːd/", us: "/rɪˈkɔːrd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "project|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈprɒdʒ.ekt/", us: "/ˈprɑː.dʒekt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "project|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/prəˈdʒekt/", us: "/prəˈdʒekt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "conduct|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈkɒn.dʌkt/", us: "/ˈkɑːn.dʌkt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "conduct|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kənˈdʌkt/", us: "/kənˈdʌkt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "attribute|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈæt.rɪ.bjuːt/", us: "/ˈæt.rə.bjuːt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "attribute|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/əˈtrɪb.juːt/", us: "/əˈtrɪb.juːt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "extract|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈek.strækt/", us: "/ˈek.strækt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "extract|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪkˈstrækt/", us: "/ɪkˈstrækt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "export|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈek.spɔːt/", us: "/ˈek.spɔːrt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "export|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪkˈspɔːt/", us: "/ɪkˈspɔːrt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "import|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈɪm.pɔːt/", us: "/ˈɪm.pɔːrt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "import|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪmˈpɔːt/", us: "/ɪmˈpɔːrt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "protest|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈprəʊ.test/", us: "/ˈproʊ.test/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "protest|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/prəˈtest/", us: "/prəˈtest/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "rebel|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈreb.əl/", us: "/ˈreb.əl/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "rebel|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/rɪˈbel/", us: "/rɪˈbel/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "convict|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈkɒn.vɪkt/", us: "/ˈkɑːn.vɪkt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "convict|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kənˈvɪkt/", us: "/kənˈvɪkt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "console|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈkɒn.səʊl/", us: "/ˈkɑːn.soʊl/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "console|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kənˈsəʊl/", us: "/kənˈsoʊl/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "ferment|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈfɜː.ment/", us: "/ˈfɝː.ment/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "ferment|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/fəˈment/", us: "/fɚˈment/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "exploit|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈek.splɔɪt/", us: "/ˈek.splɔɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "exploit|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪkˈsplɔɪt/", us: "/ɪkˈsplɔɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "convert|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈkɒn.vɜːt/", us: "/ˈkɑːn.vɝːt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "convert|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kənˈvɜːt/", us: "/kənˈvɝːt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "compress|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈkɒm.pres/", us: "/ˈkɑːm.pres/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "compress|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kəmˈpres/", us: "/kəmˈpres/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "discharge|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈdɪs.tʃɑːdʒ/", us: "/ˈdɪs.tʃɑːrdʒ/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "discharge|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/dɪsˈtʃɑːdʒ/", us: "/dɪsˈtʃɑːrdʒ/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "transplant|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈtræns.plɑːnt/", us: "/ˈtræns.plænt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "transplant|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/trænsˈplɑːnt/", us: "/trænsˈplænt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "discard|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈdɪs.kɑːd/", us: "/ˈdɪs.kɑːrd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "discard|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/dɪˈskɑːd/", us: "/dɪˈskɑːrd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "moderate|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈmɒd.ər.ət/", us: "/ˈmɑː.dɚ.ət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "moderate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈmɒd.ə.reɪt/", us: "/ˈmɑː.də.reɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "articulate|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɑːˈtɪk.jə.lət/", us: "/ɑːrˈtɪk.jə.lət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "articulate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɑːˈtɪk.jə.leɪt/", us: "/ɑːrˈtɪk.jə.leɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "elaborate|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪˈlæb.ər.ət/", us: "/ɪˈlæb.ɚ.ət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "elaborate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪˈlæb.ə.reɪt/", us: "/ɪˈlæb.ə.reɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "separate|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈsep.ər.ət/", us: "/ˈsep.ɚ.ət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "separate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈsep.ə.reɪt/", us: "/ˈsep.ə.reɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "legitimate|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/lɪˈdʒɪt.ə.mət/", us: "/ləˈdʒɪt̬.ə.mət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "estimate|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈes.tɪ.mət/", us: "/ˈes.tə.mət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "estimate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈes.tɪ.meɪt/", us: "/ˈes.tə.meɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "graduate|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈɡrædʒ.u.ət/", us: "/ˈɡrædʒ.u.ət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "graduate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈɡrædʒ.u.eɪt/", us: "/ˈɡrædʒ.u.eɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "advocate|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈæd.və.kət/", us: "/ˈæd.və.kət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "advocate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈæd.və.keɪt/", us: "/ˈæd.və.keɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "delegate|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈdel.ɪ.ɡət/", us: "/ˈdel.ə.ɡət/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "delegate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈdel.ɪ.ɡeɪt/", us: "/ˈdel.ə.ɡeɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "coordinate|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kəʊˈɔː.dɪ.neɪt/", us: "/koʊˈɔːr.də.neɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "address|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/əˈdres/", us: "/ˈæd.res/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "address|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/əˈdres/", us: "/əˈdres/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "buffet|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈbʊf.eɪ/", us: "/bəˈfeɪ/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "suspect|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈsʌs.pekt/", us: "/ˈsʌs.pekt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "suspect|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/səˈspekt/", us: "/səˈspekt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "refund|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈriː.fʌnd/", us: "/ˈriː.fʌnd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "refund|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/rɪˈfʌnd/", us: "/rɪˈfʌnd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "upgrade|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈʌp.ɡreɪd/", us: "/ˈʌp.ɡreɪd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "upgrade|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ʌpˈɡreɪd/", us: "/ʌpˈɡreɪd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "update|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈʌp.deɪt/", us: "/ˈʌp.deɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "update|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ʌpˈdeɪt/", us: "/ʌpˈdeɪt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "overlook|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌəʊ.vəˈlʊk/", us: "/ˌoʊ.vɚˈlʊk/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "compact|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kəmˈpækt/", us: "/kəmˈpækt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "compact|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈkɒm.pækt/", us: "/ˈkɑːm.pækt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "frequent|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈfriː.kwənt/", us: "/ˈfriː.kwənt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "frequent|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/frɪˈkwent/", us: "/frɪˈkwent/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "lead|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/liːd/", us: "/liːd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "live|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/lɪv/", us: "/lɪv/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "live|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/laɪv/", us: "/laɪv/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "wind|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/wɪnd/", us: "/wɪnd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "use|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/juːz/", us: "/juːz/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "use|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/juːs/", us: "/juːs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "house|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/haʊz/", us: "/haʊz/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "close|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kləʊz/", us: "/kloʊz/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "close|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kləʊs/", us: "/kloʊs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "present|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈprez.ənt/", us: "/ˈprez.ənt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "present|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/prɪˈzent/", us: "/prɪˈzent/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "produce|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/prəˈdjuːs/", us: "/prəˈduːs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "produce|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈprɒd.juːs/", us: "/ˈprɑː.duːs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "contract|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈkɒn.trækt/", us: "/ˈkɑːn.trækt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "contract|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kənˈtrækt/", us: "/kənˈtrækt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "conflict|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈkɒn.flɪkt/", us: "/ˈkɑːn.flɪkt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "conflict|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/kənˈflɪkt/", us: "/kənˈflɪkt/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "increase|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ɪnˈkriːs/", us: "/ɪnˈkriːs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "increase|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈɪŋ.kriːs/", us: "/ˈɪn.kriːs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "decrease|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/dɪˈkriːs/", us: "/dɪˈkriːs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "decrease|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈdiː.kriːs/", us: "/ˈdiː.kriːs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "survey|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈsɜː.veɪ/", us: "/ˈsɝː.veɪ/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "survey|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/səˈveɪ/", us: "/sɚˈveɪ/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        // Sửa 29 từ đơn ghép có lỗi lặp hai dấu trọng âm chính trong Wiktionary
        "bestseller|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌbestˈsel.ər/", us: "/ˌbestˈsel.ɚ/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "ceasefire|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈsiːs.faɪər/", us: "/ˈsiːs.faɪr/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "eyewitness|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈaɪ.wɪt.nəs/", us: "/ˈaɪ.wɪt.nəs/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "firstborn|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈfɜːst.bɔːn/", us: "/ˈfɝːst.bɔːrn/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "firstborn|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈfɜːst.bɔːn/", us: "/ˈfɝːst.bɔːrn/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "homemade|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌhəʊmˈmeɪd/", us: "/ˌhoʊmˈmeɪd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "hospitable|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/hɒˈspɪt.ə.bəl/", us: "/ˈhɑː.spɪ.t̬ə.bəl/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "inequality|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌɪn.ɪˈkwɒl.ə.ti/", us: "/ˌɪn.ɪˈkwɑː.lə.t̬i/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "inshore|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌɪnˈʃɔːr/", us: "/ˌɪnˈʃɔːr/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "naturalisation|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌnætʃ.rəl.aɪˈzeɪ.ʃən/", us: "/ˌnætʃ.rə.ləˈzeɪ.ʃən/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "navigation|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌnæv.ɪˈɡeɪ.ʃən/", us: "/ˌnæv.əˈɡeɪ.ʃən/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "offshore|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌɒfˈʃɔːr/", us: "/ˌɔːfˈʃɔːr/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "outspoken|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌaʊtˈspəʊ.kən/", us: "/ˌaʊtˈspoʊ.kən/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "overdrawn|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌəʊ.vəˈdrɔːn/", us: "/ˌoʊ.vɚˈdrɑːn/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "overhear|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌəʊ.vəˈhɪər/", us: "/ˌoʊ.vɚˈhɪr/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "overseas|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌəʊ.vəˈsiːz/", us: "/ˌoʊ.vɚˈsiːz/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "privatisation|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌpraɪ.və.taɪˈzeɪ.ʃən/", us: "/ˌpraɪ.və.t̬əˈzeɪ.ʃən/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "refinance|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌriːˈfaɪ.næns/", us: "/ˌriː.fəˈnæns/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "relocation|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌriː.ləʊˈkeɪ.ʃən/", us: "/ˌriː.loʊˈkeɪ.ʃən/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "representation|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌrep.rɪ.zenˈteɪ.ʃən/", us: "/ˌrep.rɪ.zenˈteɪ.ʃən/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "retake|verb": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌriːˈteɪk/", us: "/ˌriːˈteɪk/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "sightseeing|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˈsaɪt.siː.ɪŋ/", us: "/ˈsaɪt.siː.ɪŋ/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "superstition|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌsuː.pəˈstɪʃ.ən/", us: "/ˌsuː.pɚˈstɪʃ.ən/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "trainee|noun": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌtreɪˈniː/", us: "/ˌtreɪˈniː/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "underpaid|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌʌn.dəˈpeɪd/", us: "/ˌʌn.dɚˈpeɪd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "underprivileged|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌʌn.dəˈprɪv.əl.ɪdʒd/", us: "/ˌʌn.dɚˈprɪv.əl.ɪdʒd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "unfair|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌʌnˈfeər/", us: "/ˌʌnˈfer/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "widespread|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌwaɪdˈspred/", us: "/ˌwaɪdˈspred/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)"),
        "worldwide|adjective": SampleVocabularySeeder.VerifiedIPAEntry(uk: "/ˌwɜːldˈwaɪd/", us: "/ˌwɜːrldˈwaɪd/", source: "Oxford / Cambridge Curated Lexicon (POS-Verified UK/US)")
    ]

    private static let bundledEntries: [String: SampleVocabularySeeder.VerifiedIPAEntry] = {
        #if canImport(UIKit)
        var asset: NSDataAsset? = NSDataAsset(name: "VerifiedIPALexicon", bundle: .main)
        if asset == nil {
            for bundle in Bundle.allBundles {
                if let found = NSDataAsset(name: "VerifiedIPALexicon", bundle: bundle) {
                    asset = found
                    break
                }
            }
        }
        guard let data = asset?.data,
              let raw = try? JSONDecoder().decode([String: [String]].self, from: data) else {
            return [:]
        }
        var map: [String: SampleVocabularySeeder.VerifiedIPAEntry] = [:]
        map.reserveCapacity(raw.count)
        for (key, pair) in raw where pair.count >= 3 {
            let uk = pair[0]
            let us = pair[1]
            let code = pair[2]
            guard !uk.isEmpty || !us.isEmpty else { continue }
            let source: String
            switch code {
            case "c": source = "Oxford / Cambridge Curated Lexicon (UK/US)"
            case "w": source = "Wiktionary IPA-Dict (UK/US)"
            case "p": source = "Wiktionary IPA-Dict (Phrase Citation, UK/US)"
            default: source = "Verified Offline IPA Lexicon (UK/US)"
            }
            map[key] = SampleVocabularySeeder.VerifiedIPAEntry(uk: uk, us: us, source: source)
        }
        return map
        #else
        return [:]
        #endif
    }()

    public static var entryCount: Int {
        bundledEntries.count
    }

    public static func normalizedPOSKey(_ rawPOS: String) -> String {
        let low = rawPOS.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: ".", with: "")
        if low.contains("cụm danh từ") || low == "noun phrase" || low == "np" { return "noun phrase" }
        if low.contains("cụm động từ") || low == "verb phrase" || low == "phrasal verb" || low == "vp" { return "verb phrase" }
        if low.contains("cụm tính từ") || low == "adjective phrase" { return "adjective phrase" }
        if low.contains("cụm giới từ") || low == "prepositional phrase" { return "prepositional phrase" }
        if low.contains("thành ngữ") || low == "idiom" { return "idiom" }
        if low.contains("danh từ") || low == "noun" || low == "n" { return "noun" }
        if low.contains("động từ") || low == "verb" || low == "v" { return "verb" }
        if low.contains("tính từ") || low == "adjective" || low == "adj" { return "adjective" }
        if low.contains("trạng từ") || low == "adverb" || low == "adv" { return "adverb" }
        if low.contains("thán từ") || low == "interjection" || low == "interj" { return "interjection" }
        if low.contains("giới từ") || low == "preposition" || low == "prep" { return "preposition" }
        if low.contains("liên từ") || low == "conjunction" || low == "conj" { return "conjunction" }
        if low.contains("đại từ") || low == "pronoun" || low == "pron" { return "pronoun" }
        if low.contains("từ hạn định") || low == "determiner" || low == "det" { return "determiner" }
        return low
    }

    public static func normalizedTerm(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    /// Tra cứu nghiêm ngặt trong catalog curated theo đúng cặp `(word|pos)` (dùng để sửa lỗi heteronym và kiểm định chặt V56.0).
    public static func curatedLookupStrict(word: String, partOfSpeech: String? = nil) -> SampleVocabularySeeder.VerifiedIPAEntry? {
        let cleanTerm = normalizedTerm(word)
        guard !cleanTerm.isEmpty else { return nil }
        if let pos = partOfSpeech, !pos.isEmpty {
            let posKey = "\(cleanTerm)|\(normalizedPOSKey(pos))"
            if let curated = curatedPOSCatalog[posKey] {
                return curated
            }
            // Với các từ không phải heteronym có 1 mục curated không phụ thuộc POS, không dùng sai POS cho heteronym!
            if !LexicalMetadataResolver.heteronymTerms.contains(cleanTerm) {
                let singleWordMatches = curatedPOSCatalog.filter { $0.key.hasPrefix("\(cleanTerm)|") }
                if singleWordMatches.count == 1 {
                    return singleWordMatches.first?.value
                }
            }
            return nil
        }
        return nil
    }

    public static func lookup(word: String, partOfSpeech: String? = nil) -> SampleVocabularySeeder.VerifiedIPAEntry? {
        let cleanTerm = normalizedTerm(word)
        guard !cleanTerm.isEmpty else { return nil }
        if let pos = partOfSpeech, !pos.isEmpty {
            let posKey = "\(cleanTerm)|\(normalizedPOSKey(pos))"
            if let curated = curatedPOSCatalog[posKey] {
                return curated
            }
        } else {
            let genericMatches = curatedPOSCatalog.first(where: { $0.key.hasPrefix("\(cleanTerm)|") })?.value
            if let genericMatches {
                return genericMatches
            }
        }
        return bundledEntries[cleanTerm]
    }
}

/// Dedicated seeder for the 20 mandatory sample vocabulary words in Scrollingo.
/// Guarantees immediate functional testing on first launch and provides reset capability.
@MainActor
public enum SampleVocabularySeeder {

    public struct SampleWordDefinition {
        public let word: String
        public let ipa: String
        public let vietnameseMeaning: String
        public let partOfSpeech: String
        public let topicName: String
        public let exampleSentence: String
        public let exampleTranslation: String
        public let learningStatus: String // "new", "learning", "reviewing", "mastered"
        public let repetitionLevel: Int
        public let intervalDays: Int
        public let isDueToday: Bool
    }

    public static let sampleWords: [SampleWordDefinition] = [
        // 1. Car (New)
        SampleWordDefinition(
            word: "Car",
            ipa: "/kɑːr/",
            vietnameseMeaning: "Xe ô tô",
            partOfSpeech: "noun",
            topicName: "Daily Life",
            exampleSentence: "He drives a new car to work every day.",
            exampleTranslation: "Anh ấy lái xe ô tô mới đi làm mỗi ngày.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // 2. House (New)
        SampleWordDefinition(
            word: "House",
            ipa: "/haʊs/",
            vietnameseMeaning: "Ngôi nhà",
            partOfSpeech: "noun",
            topicName: "Daily Life",
            exampleSentence: "They live in a beautiful house near the park.",
            exampleTranslation: "Họ sống trong một ngôi nhà đẹp gần công viên.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // 3. Apple (New)
        SampleWordDefinition(
            word: "Apple",
            ipa: "/ˈæp.əl/",
            vietnameseMeaning: "Quả táo",
            partOfSpeech: "noun",
            topicName: "Daily Life",
            exampleSentence: "An apple a day keeps the doctor away.",
            exampleTranslation: "Mỗi ngày một quả táo giúp tránh xa bác sĩ.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // 4. Water (New)
        SampleWordDefinition(
            word: "Water",
            ipa: "/ˈwɔː.tər/",
            vietnameseMeaning: "Nước",
            partOfSpeech: "noun",
            topicName: "Daily Life",
            exampleSentence: "Drinking enough water is essential for your health.",
            exampleTranslation: "Uống đủ nước là điều thiết yếu cho sức khỏe của bạn.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // 5. Book (New)
        SampleWordDefinition(
            word: "Book",
            ipa: "/bʊk/",
            vietnameseMeaning: "Quyển sách",
            partOfSpeech: "noun",
            topicName: "Education",
            exampleSentence: "She is reading a captivating book about science.",
            exampleTranslation: "Cô ấy đang đọc một quyển sách lôi cuốn về khoa học.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // 6. Computer (Learning)
        SampleWordDefinition(
            word: "Computer",
            ipa: "/kəmˈpjuː.tər/",
            vietnameseMeaning: "Máy tính",
            partOfSpeech: "noun",
            topicName: "Technology",
            exampleSentence: "Modern computers are incredibly fast and efficient.",
            exampleTranslation: "Máy tính hiện đại nhanh và hiệu quả một cách kinh ngạc.",
            learningStatus: "learning",
            repetitionLevel: 1,
            intervalDays: 1,
            isDueToday: true
        ),
        // 7. Teacher (Learning)
        SampleWordDefinition(
            word: "Teacher",
            ipa: "/ˈtiː.tʃər/",
            vietnameseMeaning: "Giáo viên",
            partOfSpeech: "noun",
            topicName: "Education",
            exampleSentence: "The teacher explained the lesson clearly to everyone.",
            exampleTranslation: "Giáo viên đã giải thích bài học rất rõ ràng cho mọi người.",
            learningStatus: "learning",
            repetitionLevel: 1,
            intervalDays: 1,
            isDueToday: true
        ),
        // 8. Student (Learning)
        SampleWordDefinition(
            word: "Student",
            ipa: "/ˈstuː.dənt/",
            vietnameseMeaning: "Học sinh, sinh viên",
            partOfSpeech: "noun",
            topicName: "Education",
            exampleSentence: "Every student should practice vocabulary daily.",
            exampleTranslation: "Mỗi học sinh nên luyện tập từ vựng hàng ngày.",
            learningStatus: "learning",
            repetitionLevel: 2,
            intervalDays: 3,
            isDueToday: true
        ),
        // 9. Hospital (Learning)
        SampleWordDefinition(
            word: "Hospital",
            ipa: "/ˈhɒs.pɪ.təl/",
            vietnameseMeaning: "Bệnh viện",
            partOfSpeech: "noun",
            topicName: "Health",
            exampleSentence: "The doctor works at the central hospital in the city.",
            exampleTranslation: "Bác sĩ làm việc tại bệnh viện trung tâm của thành phố.",
            learningStatus: "learning",
            repetitionLevel: 2,
            intervalDays: 3,
            isDueToday: false
        ),
        // 10. Medicine (Learning)
        SampleWordDefinition(
            word: "Medicine",
            ipa: "/ˈmed.ɪ.sɪn/",
            vietnameseMeaning: "Thuốc",
            partOfSpeech: "noun",
            topicName: "Health",
            exampleSentence: "Take this medicine after meals as instructed.",
            exampleTranslation: "Uống loại thuốc này sau bữa ăn theo đúng hướng dẫn.",
            learningStatus: "learning",
            repetitionLevel: 2,
            intervalDays: 3,
            isDueToday: false
        ),
        // 11. Architect (Reviewing)
        SampleWordDefinition(
            word: "Architect",
            ipa: "/ˈɑː.kɪ.tekt/",
            vietnameseMeaning: "Kiến trúc sư",
            partOfSpeech: "noun",
            topicName: "Architecture",
            exampleSentence: "The architect designed an eco-friendly tower.",
            exampleTranslation: "Kiến trúc sư đã thiết kế một tòa tháp thân thiện môi trường.",
            learningStatus: "reviewing",
            repetitionLevel: 3,
            intervalDays: 7,
            isDueToday: false
        ),
        // 12. Building (Reviewing)
        SampleWordDefinition(
            word: "Building",
            ipa: "/ˈbɪl.dɪŋ/",
            vietnameseMeaning: "Tòa nhà",
            partOfSpeech: "noun",
            topicName: "Architecture",
            exampleSentence: "That building was constructed in 2020.",
            exampleTranslation: "Tòa nhà đó được xây dựng vào năm 2020.",
            learningStatus: "reviewing",
            repetitionLevel: 3,
            intervalDays: 7,
            isDueToday: false
        ),
        // 13. Design (Reviewing)
        SampleWordDefinition(
            word: "Design",
            ipa: "/dɪˈzaɪn/",
            vietnameseMeaning: "Thiết kế",
            partOfSpeech: "verb",
            topicName: "Architecture",
            exampleSentence: "Good design solves real human problems.",
            exampleTranslation: "Thiết kế tốt giải quyết các vấn đề thực tế của con người.",
            learningStatus: "reviewing",
            repetitionLevel: 4,
            intervalDays: 14,
            isDueToday: false
        ),
        // 14. Efficient (Reviewing)
        SampleWordDefinition(
            word: "Efficient",
            ipa: "/ɪˈfɪʃ.ənt/",
            vietnameseMeaning: "Hiệu quả",
            partOfSpeech: "adjective",
            topicName: "Work",
            exampleSentence: "She found an efficient way to study vocabulary.",
            exampleTranslation: "Cô ấy đã tìm ra một cách học từ vựng hiệu quả.",
            learningStatus: "reviewing",
            repetitionLevel: 4,
            intervalDays: 14,
            isDueToday: false
        ),
        // 15. Improve (Reviewing)
        SampleWordDefinition(
            word: "Improve",
            ipa: "/ɪmˈpruːv/",
            vietnameseMeaning: "Cải thiện",
            partOfSpeech: "verb",
            topicName: "Education",
            exampleSentence: "Consistent review helps improve your long-term memory.",
            exampleTranslation: "Ôn tập đều đặn giúp cải thiện trí nhớ dài hạn của bạn.",
            learningStatus: "reviewing",
            repetitionLevel: 4,
            intervalDays: 14,
            isDueToday: false
        ),
        // 16. Achieve (Mastered)
        SampleWordDefinition(
            word: "Achieve",
            ipa: "/əˈtʃiːv/",
            vietnameseMeaning: "Đạt được",
            partOfSpeech: "verb",
            topicName: "Work",
            exampleSentence: "You can achieve your learning goals step by step.",
            exampleTranslation: "Bạn có thể đạt được mục tiêu học tập từng bước một.",
            learningStatus: "mastered",
            repetitionLevel: 5,
            intervalDays: 30,
            isDueToday: false
        ),
        // 17. Opportunity (Mastered)
        SampleWordDefinition(
            word: "Opportunity",
            ipa: "/ˌɒp.əˈtjuː.nə.ti/",
            vietnameseMeaning: "Cơ hội",
            partOfSpeech: "noun",
            topicName: "Work",
            exampleSentence: "Every challenge is an opportunity to learn.",
            exampleTranslation: "Mỗi thử thách là một cơ hội để học hỏi.",
            learningStatus: "mastered",
            repetitionLevel: 5,
            intervalDays: 30,
            isDueToday: false
        ),
        // 18. Travel (Mastered)
        SampleWordDefinition(
            word: "Travel",
            ipa: "/ˈtræv.əl/",
            vietnameseMeaning: "Du lịch",
            partOfSpeech: "verb",
            topicName: "Travel",
            exampleSentence: "They love to travel and explore new cultures.",
            exampleTranslation: "Họ thích đi du lịch và khám phá những nền văn hóa mới.",
            learningStatus: "mastered",
            repetitionLevel: 5,
            intervalDays: 30,
            isDueToday: false
        ),
        // 19. Journey (Mastered)
        SampleWordDefinition(
            word: "Journey",
            ipa: "/ˈdʒɜː.ni/",
            vietnameseMeaning: "Hành trình",
            partOfSpeech: "noun",
            topicName: "Travel",
            exampleSentence: "The journey of learning a language is deeply rewarding.",
            exampleTranslation: "Hành trình học một ngôn ngữ rất bổ ích.",
            learningStatus: "mastered",
            repetitionLevel: 5,
            intervalDays: 30,
            isDueToday: false
        ),
        // 20. hairdryer (Mastered)
        SampleWordDefinition(
            word: "hairdryer",
            ipa: "/ˈheəˌdraɪ.ər/",
            vietnameseMeaning: "Máy sấy tóc",
            partOfSpeech: "noun",
            topicName: "Daily Life",
            exampleSentence: "He used a hairdryer before leaving home.",
            exampleTranslation: "Anh ấy dùng máy sấy tóc trước khi ra khỏi nhà.",
            learningStatus: "mastered",
            repetitionLevel: 5,
            intervalDays: 30,
            isDueToday: false
        )
    ]

    /// Bộ từ vựng mở rộng chất lượng cao cho các Collection Khám phá (Explore Collections — V15.0 §3.4 & §4.3)
    /// Mỗi từ có đầy đủ IPA chuẩn, nghĩa tiếng Việt, từ loại, câu ví dụ tiếng Anh và bản dịch tiếng Việt.
    public static let extendedCatalogWords: [SampleWordDefinition] = [
        // Communication (Tiếng Anh giao tiếp)
        SampleWordDefinition(
            word: "Conversation",
            ipa: "/ˌkɒn.vəˈseɪ.ʃən/",
            vietnameseMeaning: "Cuộc trò chuyện",
            partOfSpeech: "noun",
            topicName: "Communication",
            exampleSentence: "We had an inspiring conversation over coffee this morning.",
            exampleTranslation: "Chúng tôi đã có một cuộc trò chuyện đầy cảm hứng bên tách cà phê sáng nay.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Express",
            ipa: "/ɪkˈspres/",
            vietnameseMeaning: "Bày tỏ, diễn đạt",
            partOfSpeech: "verb",
            topicName: "Communication",
            exampleSentence: "Learning vocabulary helps you express your ideas clearly.",
            exampleTranslation: "Học từ vựng giúp bạn diễn đạt ý tưởng của mình một cách rõ ràng.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Clarify",
            ipa: "/ˈklær.ɪ.faɪ/",
            vietnameseMeaning: "Làm rõ, giải thích rõ",
            partOfSpeech: "verb",
            topicName: "Communication",
            exampleSentence: "Could you clarify the main point of your proposal?",
            exampleTranslation: "Bạn có thể làm rõ điểm chính trong đề xuất của mình không?",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // Business (Tiếng Anh thương mại)
        SampleWordDefinition(
            word: "Negotiate",
            ipa: "/nɪˈɡəʊ.ʃi.eɪt/",
            vietnameseMeaning: "Đàm phán, thương lượng",
            partOfSpeech: "verb",
            topicName: "Business",
            exampleSentence: "Both teams met to negotiate the terms of the contract.",
            exampleTranslation: "Cả hai đội đã gặp nhau để đàm phán các điều khoản của hợp đồng.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Revenue",
            ipa: "/ˈrev.ən.juː/",
            vietnameseMeaning: "Doanh thu",
            partOfSpeech: "noun",
            topicName: "Business",
            exampleSentence: "The company increased its annual revenue by twenty percent.",
            exampleTranslation: "Công ty đã tăng doanh thu hàng năm thêm hai mươi phần trăm.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Strategy",
            ipa: "/ˈstræt.ə.dʒi/",
            vietnameseMeaning: "Chiến lược",
            partOfSpeech: "noun",
            topicName: "Business",
            exampleSentence: "A clear marketing strategy attracts loyal customers.",
            exampleTranslation: "Một chiến lược tiếp thị rõ ràng thu hút khách hàng trung thành.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // IELTS / TOEIC
        SampleWordDefinition(
            word: "Sustainable",
            ipa: "/səˈsteɪ.nə.bəl/",
            vietnameseMeaning: "Bền vững",
            partOfSpeech: "adjective",
            topicName: "IELTS / TOEIC",
            exampleSentence: "Renewable energy is essential for sustainable development.",
            exampleTranslation: "Năng lượng tái tạo là yếu tố thiết yếu cho sự phát triển bền vững.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Significant",
            ipa: "/sɪɡˈnɪf.ɪ.kənt/",
            vietnameseMeaning: "Đáng kể, quan trọng",
            partOfSpeech: "adjective",
            topicName: "IELTS / TOEIC",
            exampleSentence: "Daily reading makes a significant difference in your vocabulary.",
            exampleTranslation: "Đọc sách mỗi ngày tạo ra sự khác biệt đáng kể cho vốn từ của bạn.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Perspective",
            ipa: "/pəˈspek.tɪv/",
            vietnameseMeaning: "Góc nhìn, quan điểm",
            partOfSpeech: "noun",
            topicName: "IELTS / TOEIC",
            exampleSentence: "Traveling abroad gives you a fresh perspective on life.",
            exampleTranslation: "Đi du lịch nước ngoài mang lại cho bạn một góc nhìn mới mẻ về cuộc sống.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // Architecture / Nội thất (bổ sung từ Furniture kinh điển §5)
        SampleWordDefinition(
            word: "Furniture",
            ipa: "/ˈfɜː.nɪ.tʃər/",
            vietnameseMeaning: "Nội thất",
            partOfSpeech: "noun",
            topicName: "Architecture",
            exampleSentence: "They bought wooden furniture for the living room.",
            exampleTranslation: "Họ đã mua đồ nội thất bằng gỗ cho phòng khách.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // Technology / Tiếng Anh CNTT
        SampleWordDefinition(
            word: "Algorithm",
            ipa: "/ˈæl.ɡə.rɪð.əm/",
            vietnameseMeaning: "Thuật toán",
            partOfSpeech: "noun",
            topicName: "Technology",
            exampleSentence: "The spacing algorithm schedules words right before you forget them.",
            exampleTranslation: "Thuật toán lặp lại lên lịch ôn từ ngay trước khi bạn quên chúng.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Database",
            ipa: "/ˈdeɪ.tə.beɪs/",
            vietnameseMeaning: "Cơ sở dữ liệu",
            partOfSpeech: "noun",
            topicName: "Technology",
            exampleSentence: "All your vocabulary progress is stored safely in the local database.",
            exampleTranslation: "Toàn bộ tiến độ từ vựng của bạn được lưu an toàn trong cơ sở dữ liệu cục bộ.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // Health (Sức khỏe)
        SampleWordDefinition(
            word: "Symptom",
            ipa: "/ˈsɪmp.təm/",
            vietnameseMeaning: "Triệu chứng",
            partOfSpeech: "noun",
            topicName: "Health",
            exampleSentence: "Fever is a common symptom of viral infection.",
            exampleTranslation: "Sốt là một triệu chứng phổ biến của nhiễm vi-rút.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Nutrition",
            ipa: "/njuːˈtrɪʃ.ən/",
            vietnameseMeaning: "Dinh dưỡng",
            partOfSpeech: "noun",
            topicName: "Health",
            exampleSentence: "Balanced nutrition supports immune health and daily focus.",
            exampleTranslation: "Dinh dưỡng cân bằng hỗ trợ sức khỏe miễn dịch và sự tập trung hằng ngày.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // IELTS
        SampleWordDefinition(
            word: "Analyze",
            ipa: "/ˈæn.əl.aɪz/",
            vietnameseMeaning: "Phân tích",
            partOfSpeech: "verb",
            topicName: "IELTS",
            exampleSentence: "Researchers analyze survey data before drawing conclusions.",
            exampleTranslation: "Các nhà nghiên cứu phân tích dữ liệu khảo sát trước khi rút ra kết luận.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Hypothesis",
            ipa: "/haɪˈpɒθ.ə.sɪs/",
            vietnameseMeaning: "Giả thuyết",
            partOfSpeech: "noun",
            topicName: "IELTS",
            exampleSentence: "The experiment tested their hypothesis about sleep quality.",
            exampleTranslation: "Thí nghiệm đã kiểm chứng giả thuyết của họ về chất lượng giấc ngủ.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Criterion",
            ipa: "/kraɪˈtɪə.ri.ən/",
            vietnameseMeaning: "Tiêu chí",
            partOfSpeech: "noun",
            topicName: "IELTS",
            exampleSentence: "Accuracy is the primary criterion for evaluating test results.",
            exampleTranslation: "Độ chính xác là tiêu chí hàng đầu để đánh giá kết quả bài thi.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        // TOEIC
        SampleWordDefinition(
            word: "Deadline",
            ipa: "/ˈded.laɪn/",
            vietnameseMeaning: "Hạn chót",
            partOfSpeech: "noun",
            topicName: "TOEIC",
            exampleSentence: "We need to submit the quarterly report before Friday's deadline.",
            exampleTranslation: "Chúng ta cần nộp báo cáo quý trước hạn chót thứ Sáu.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Invoice",
            ipa: "/ˈɪn.vɔɪs/",
            vietnameseMeaning: "Hóa đơn",
            partOfSpeech: "noun",
            topicName: "TOEIC",
            exampleSentence: "Please check the invoice total before approving the payment.",
            exampleTranslation: "Vui lòng kiểm tra tổng tiền trên hóa đơn trước khi duyệt thanh toán.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        ),
        SampleWordDefinition(
            word: "Agenda",
            ipa: "/əˈdʒen.də/",
            vietnameseMeaning: "Chương trình nghị sự, lịch họp",
            partOfSpeech: "noun",
            topicName: "TOEIC",
            exampleSentence: "Budget planning is the first item on today's meeting agenda.",
            exampleTranslation: "Lập kế hoạch ngân sách là mục đầu tiên trong chương trình cuộc họp hôm nay.",
            learningStatus: "new",
            repetitionLevel: 0,
            intervalDays: 0,
            isDueToday: true
        )
    ]

    /// Đảm bảo các Collection chuyên biệt như IELTS, TOEIC cũng có sẵn trong kho "Bộ từ có sẵn" với dữ liệu từ vựng thật (V18.0 §1.3).
    public static func ensureBuiltInCatalogCollections(context: ModelContext) {
        let existingTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        let extraCatalogDefs: [(name: String, icon: String, hex: String, summary: String)] = [
            ("IELTS", "star.circle.fill", "6366F1", "Từ vựng học thuật và phân tích thường gặp trong IELTS."),
            ("TOEIC", "doc.text.fill", "2563EB", "Từ vựng văn phòng, hợp đồng và lịch trình công việc TOEIC.")
        ]

        var didInsert = false
        for item in extraCatalogDefs {
            if let existing = existingTopics.first(where: { $0.name.caseInsensitiveCompare(item.name) == .orderedSame }) {
                if existing.words.isEmpty {
                    ensureBuiltInWordsForCollection(existing, context: context)
                }
            } else {
                let col = VocabularyTopic(
                    name: item.name,
                    iconName: item.icon,
                    colorHex: item.hex,
                    isDefault: false,
                    isEnabled: true,
                    isInMyLibrary: false,
                    sourceTypeRaw: CollectionSourceType.builtIn.rawValue,
                    summaryText: item.summary
                )
                context.insert(col)
                didInsert = true
                ensureBuiltInWordsForCollection(col, context: context)
            }
        }

        if didInsert {
            try? context.save()
        }
    }

    /// Đảm bảo một Collection có sẵn từ vựng thực tế khi người dùng nhấn "Thêm bộ từ" từ mục Khám phá (V15.0 §3.4 & §4.2).
    /// Không tạo bản sao trùng nếu từ đã tồn tại trong cơ sở dữ liệu (TC08).
    @discardableResult
    public static func ensureBuiltInWordsForCollection(_ collection: VocabularyTopic, context: ModelContext) -> Int {
        let matchingDefinitions = (sampleWords + extendedCatalogWords).filter {
            $0.topicName.caseInsensitiveCompare(collection.name) == .orderedSame
        }
        guard !matchingDefinitions.isEmpty else { return 0 }

        let allWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        var existingByWord = Dictionary(grouping: allWords, by: { $0.word.lowercased() })
        var addedOrLinkedCount = 0

        for item in matchingDefinitions {
            let key = item.word.lowercased()
            if let existing = existingByWord[key]?.first {
                if !existing.topics.contains(where: { $0.id == collection.id }) {
                    existing.topics.append(collection)
                    addedOrLinkedCount += 1
                }
            } else {
                let defaultSense = builtInSenses(for: item.word).first
                let matchedExample = defaultSense?.contextualExample(forTopics: [collection.name])
                let newWord = VocabularyWord(
                    word: item.word,
                    partOfSpeech: item.partOfSpeech,
                    ipa: item.ipa,
                    vietnameseMeaning: item.vietnameseMeaning,
                    englishDefinition: defaultSense?.explanation,
                    exampleSentence: matchedExample?.sentence ?? item.exampleSentence,
                    exampleTranslation: matchedExample?.translation ?? item.exampleTranslation,
                    isFavorite: false,
                    learningStatusRaw: "new",
                    repetitionLevel: 0,
                    intervalDays: 0,
                    multipleChoicePassed: false,
                    writingPassed: false,
                    speakingPassed: false,
                    cefrLevel: defaultSense?.cefrLevel ?? defaultCEFR(forSampleWord: item.word),
                    collocationsRaw: defaultSense?.collocations.prefix(3).joined(separator: "|"),
                    commonMistakeTip: defaultSense?.commonMistakeTip,
                    grammarPattern: defaultSense?.grammarPattern,
                    registerTag: defaultSense?.registerTag,
                    writingExampleSentence: defaultSense?.writingExampleSentence,
                    writingExampleTranslation: defaultSense?.writingExampleTranslation,
                    senseIdentifier: defaultSense?.senseIdentifier,
                    topics: [collection]
                )
                let curatedExtras = CuratedExampleBank.examples(
                    forWord: newWord.word,
                    partOfSpeech: newWord.partOfSpeech,
                    meaning: newWord.vietnameseMeaning
                ).filter {
                    ContextSelector.contextFingerprint(for: $0.sentence) != ContextSelector.contextFingerprint(for: newWord.exampleSentence)
                }
                if !curatedExtras.isEmpty {
                    newWord.additionalExamplesRaw = curatedExtras.map { "\($0.sentence) :: \($0.translation)" }.joined(separator: " | ")
                }
                context.insert(newWord)
                existingByWord[key] = [newWord]
                addedOrLinkedCount += 1
            }
        }
        if addedOrLinkedCount > 0 {
            collection.recalculateCachedSummary()
            try? context.save()
        }
        return addedOrLinkedCount
    }

    /// Seeds sample words into the provided ModelContext if not already present.
    /// Khi `preserveSampleProgress == false` (mặc định cho người dùng cài mới thực tế), toàn bộ 20 từ mẫu bắt đầu sạch ở trạng thái `.newWord` (`0 từ đã học`).
    @discardableResult
    public static func seedDefaultWordsIfNeeded(
        context: ModelContext,
        preserveSampleProgress: Bool = true
    ) -> Int {
        var insertedCount = 0

        // Fetch existing topics to link words
        let topicDescriptor = FetchDescriptor<VocabularyTopic>()
        let existingTopics = (try? context.fetch(topicDescriptor)) ?? []
        let topicMap = Dictionary(grouping: existingTopics, by: { $0.name.lowercased() })

        // Fetch existing words to prevent duplicates
        let wordDescriptor = FetchDescriptor<VocabularyWord>()
        let existingWords = (try? context.fetch(wordDescriptor)) ?? []
        let existingWordSet = Set(existingWords.map { $0.word.lowercased() })

        let now = Date()

        for sample in sampleWords {
            guard !existingWordSet.contains(sample.word.lowercased()) else {
                continue
            }

            let effectiveStatus = preserveSampleProgress ? sample.learningStatus : "new"
            let effectiveRepLevel = preserveSampleProgress ? sample.repetitionLevel : 0
            let effectiveInterval = preserveSampleProgress ? sample.intervalDays : 0
            let effectiveCorrectCount = preserveSampleProgress ? (sample.repetitionLevel * 2) : 0
            let effectiveFavorite = preserveSampleProgress && (sample.learningStatus == "mastered")
            let effectiveMemoryLevelRaw: String? = preserveSampleProgress ? nil : WordMemoryLevel.newWord.rawValue
            let effectiveFamiliarizationRaw = (preserveSampleProgress && sample.repetitionLevel > 0)
                ? FamiliarizationState.readyForPractice.rawValue
                : FamiliarizationState.unseen.rawValue
            let effectiveIntroducedAt: Date? = (preserveSampleProgress && sample.repetitionLevel > 0)
                ? now.addingTimeInterval(-86400)
                : nil
            let effectiveLastReviewedAt: Date? = (preserveSampleProgress && sample.repetitionLevel > 0)
                ? now.addingTimeInterval(-86400)
                : nil
            let effectiveCreatedAt: Date = preserveSampleProgress
                ? now.addingTimeInterval(-Double(sample.repetitionLevel + 1) * 86400)
                : now

            let nextReview: Date
            if !preserveSampleProgress {
                nextReview = now
            } else if sample.isDueToday {
                nextReview = now.addingTimeInterval(-3600) // 1 hour in the past -> due right now
            } else {
                nextReview = Calendar.current.date(byAdding: .day, value: sample.intervalDays, to: now) ?? now
            }

            let defaultSense = builtInSenses(for: sample.word).first
            let word = VocabularyWord(
                word: sample.word,
                partOfSpeech: sample.partOfSpeech,
                ipa: sample.ipa,
                vietnameseMeaning: sample.vietnameseMeaning,
                englishDefinition: defaultSense?.explanation,
                exampleSentence: sample.exampleSentence,
                exampleTranslation: sample.exampleTranslation,
                isFavorite: effectiveFavorite,
                learningStatusRaw: effectiveStatus,
                repetitionLevel: effectiveRepLevel,
                intervalDays: effectiveInterval,
                correctCount: effectiveCorrectCount,
                incorrectCount: 0,
                hintUsageCount: 0,
                cefrLevel: defaultSense?.cefrLevel ?? defaultCEFR(forSampleWord: sample.word),
                familiarizationStateRaw: effectiveFamiliarizationRaw,
                introducedAt: effectiveIntroducedAt,
                collocationsRaw: defaultSense?.collocations.prefix(3).joined(separator: "|"),
                commonMistakeTip: defaultSense?.commonMistakeTip,
                grammarPattern: defaultSense?.grammarPattern,
                registerTag: defaultSense?.registerTag,
                writingExampleSentence: defaultSense?.writingExampleSentence,
                writingExampleTranslation: defaultSense?.writingExampleTranslation,
                senseIdentifier: defaultSense?.senseIdentifier,
                createdAt: effectiveCreatedAt,
                lastReviewedAt: effectiveLastReviewedAt,
                nextReviewAt: nextReview
            )
            word.memoryLevelRaw = effectiveMemoryLevelRaw
            let curatedExtras = CuratedExampleBank.examples(
                forWord: word.word,
                partOfSpeech: word.partOfSpeech,
                meaning: word.vietnameseMeaning
            ).filter {
                ContextSelector.contextFingerprint(for: $0.sentence) != ContextSelector.contextFingerprint(for: word.exampleSentence)
            }
            if !curatedExtras.isEmpty {
                word.additionalExamplesRaw = curatedExtras.map { "\($0.sentence) :: \($0.translation)" }.joined(separator: " | ")
            }

            // Link topic if available
            if let matchedTopic = topicMap[sample.topicName.lowercased()]?.first {
                word.topics = [matchedTopic]
            }

            context.insert(word)
            insertedCount += 1
        }

        if insertedCount > 0 {
            var updatedIDs = Set<UUID>()
            for group in topicMap.values {
                for topic in group where updatedIDs.insert(topic.id).inserted {
                    topic.recalculateCachedSummary(now: now)
                }
            }
            try? context.save()
        }

        return insertedCount
    }

    /// Resets all words in the context and re-seeds the pristine 20 sample words.
    public static func resetSampleData(context: ModelContext) {
        let descriptor = FetchDescriptor<VocabularyWord>()
        if let existing = try? context.fetch(descriptor) {
            for word in existing {
                context.delete(word)
            }
            try? context.save()
        }

        seedDefaultWordsIfNeeded(context: context)
    }

    // MARK: - V17.0 VocabularySuggestionService (Bulk Lookup up to 5 words, Multi-sense & Topic Management)

    /// Ví dụ ngữ cảnh gắn với chủ đề cụ thể (V19.0 §6, TC18)
    public struct TopicExample: Equatable, Sendable {
        public var sentence: String
        public var translation: String

        public init(sentence: String, translation: String) {
            self.sentence = sentence
            self.translation = translation
        }
    }

    /// Một nghĩa (sense) được đề xuất cho một từ tiếng Anh (§5.2 & §5.3 V17.0 + V19.0 6-Layer Knowledge)
    public struct WordSenseSuggestion: Identifiable, Equatable, Sendable {
        public let id: UUID
        public var partOfSpeech: String
        public var ipa: String
        public var vietnameseMeaning: String
        public var cefrLevel: String?
        public var explanation: String
        public var exampleSentence: String
        public var exampleTranslation: String
        public var collocations: [String]
        public var commonMistakeTip: String?
        public var grammarPattern: String?
        public var registerTag: String?
        public var writingExampleSentence: String?
        public var writingExampleTranslation: String?
        public var senseIdentifier: String?
        public var contextualExamplesByTopic: [String: TopicExample]

        public init(
            id: UUID = UUID(),
            partOfSpeech: String,
            ipa: String,
            vietnameseMeaning: String,
            cefrLevel: String? = nil,
            explanation: String,
            exampleSentence: String,
            exampleTranslation: String,
            collocations: [String] = [],
            commonMistakeTip: String? = nil,
            grammarPattern: String? = nil,
            registerTag: String? = nil,
            writingExampleSentence: String? = nil,
            writingExampleTranslation: String? = nil,
            senseIdentifier: String? = nil,
            contextualExamplesByTopic: [String: TopicExample] = [:]
        ) {
            self.id = id
            self.partOfSpeech = partOfSpeech
            self.ipa = ipa
            self.vietnameseMeaning = vietnameseMeaning
            self.cefrLevel = cefrLevel
            self.explanation = explanation
            self.exampleSentence = exampleSentence
            self.exampleTranslation = exampleTranslation
            self.collocations = collocations
            self.commonMistakeTip = commonMistakeTip
            self.grammarPattern = grammarPattern
            self.registerTag = registerTag
            self.writingExampleSentence = writingExampleSentence
            self.writingExampleTranslation = writingExampleTranslation
            self.senseIdentifier = senseIdentifier
            self.contextualExamplesByTopic = contextualExamplesByTopic
        }

        /// Trả về ví dụ phù hợp với Collection / Topic của người dùng nếu có (V19.0 §6, TC18)
        public func contextualExample(forTopics topicNames: [String]) -> TopicExample? {
            let normalizedTargets = topicNames
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
                .filter { !$0.isEmpty }
            guard !normalizedTargets.isEmpty else { return nil }

            for topic in normalizedTargets {
                if let direct = contextualExamplesByTopic[topic] {
                    return direct
                }
                for (key, value) in contextualExamplesByTopic {
                    if topic.contains(key) || key.contains(topic) {
                        return value
                    }
                }
            }
            return nil
        }
    }

    /// Một mục từ đã tra cứu trong danh sách thêm hàng loạt (tối đa 5 từ/lần — §5 V17.0)
    public struct BulkWordSuggestionItem: Identifiable, Equatable, Sendable {
        public let id: UUID
        public var term: String
        public var senses: [WordSenseSuggestion]
        public var selectedSenseIndex: Int
        public var isIncludedForSave: Bool
        public var validationError: String?

        public var activeSense: WordSenseSuggestion {
            get {
                guard !senses.isEmpty else {
                    return WordSenseSuggestion(
                        partOfSpeech: "noun",
                        ipa: "",
                        vietnameseMeaning: "",
                        cefrLevel: nil,
                        explanation: "",
                        exampleSentence: "",
                        exampleTranslation: ""
                    )
                }
                let idx = min(max(0, selectedSenseIndex), senses.count - 1)
                return senses[idx]
            }
            set {
                guard !senses.isEmpty else {
                    senses = [newValue]
                    selectedSenseIndex = 0
                    return
                }
                let idx = min(max(0, selectedSenseIndex), senses.count - 1)
                senses[idx] = newValue
            }
        }

        public init(
            id: UUID = UUID(),
            term: String,
            senses: [WordSenseSuggestion],
            selectedSenseIndex: Int = 0,
            isIncludedForSave: Bool = true,
            validationError: String? = nil
        ) {
            self.id = id
            self.term = term
            self.senses = senses
            self.selectedSenseIndex = selectedSenseIndex
            self.isIncludedForSave = isIncludedForSave
            self.validationError = validationError
        }
    }

    /// Tách và chuẩn hóa văn bản nhiều dòng (tối đa 5 từ/cụm từ hợp lệ mỗi lần — §5.1 TC16–TC20):
    /// - Trim khoảng trắng.
    /// - Loại bỏ dòng rỗng.
    /// - Kiểm tra trùng (case-insensitive) trong cùng lần nhập.
    /// - Giữ nguyên cụm từ trên cùng 1 dòng (không tự chia một cụm từ thành nhiều từ).
    /// - Giới hạn tối đa 5 mục và báo lại nếu vượt quá 5 dòng.
    public static func parseBulkInputLines(_ rawText: String, maxCount: Int = 5) -> (validTerms: [String], duplicateTerms: [String], droppedOverflowCount: Int) {
        let lines = rawText.components(separatedBy: .newlines)
        var valid: [String] = []
        var duplicates: [String] = []
        var seen = Set<String>()
        var overflow = 0

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            if seen.contains(key) {
                duplicates.append(trimmed)
                continue
            }
            seen.insert(key)
            if valid.count < maxCount {
                valid.append(trimmed)
            } else {
                overflow += 1
            }
        }
        return (valid, duplicates, overflow)
    }

    /// Tra cứu thông tin đề xuất cho danh sách từ (Part of Speech, IPA, Vietnamese Meaning, CEFR nếu xác thực, Explanation, Example, Translation — §5.2 & §5.3)
    public static func lookupSuggestions(for rawText: String) -> (items: [BulkWordSuggestionItem], overflowCount: Int, duplicates: [String]) {
        let parsed = parseBulkInputLines(rawText, maxCount: 5)
        let items = parsed.validTerms.map { term in
            let senses = builtInSenses(for: term)
            return BulkWordSuggestionItem(term: term, senses: senses, selectedSenseIndex: 0)
        }
        return (items, parsed.droppedOverflowCount, parsed.duplicateTerms)
    }

    /// Kho từ điển nội bộ đã kiểm chứng chất lượng theo chuẩn 6 lớp `studyVocab(1).pdf` (kèm hỗ trợ đa nghĩa & ví dụ theo chủ đề)
    public static func builtInSenses(for term: String) -> [WordSenseSuggestion] {
        let key = term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let curatedMultiSenseDictionary: [String: [WordSenseSuggestion]] = [
            "reliable": [
                WordSenseSuggestion(
                    partOfSpeech: "adjective",
                    ipa: "/rɪˈlaɪ.ə.bəl/",
                    vietnameseMeaning: "đáng tin cậy",
                    cefrLevel: "B1",
                    explanation: "Có thể tin tưởng vì luôn hoạt động ổn định, chính xác hoặc giữ đúng cam kết.",
                    exampleSentence: "She is a very reliable colleague.",
                    exampleTranslation: "Cô ấy là một đồng nghiệp rất đáng tin cậy.",
                    collocations: ["reliable source", "reliable supplier", "reliable information"],
                    commonMistakeTip: "Không dùng: trustful information → Nên dùng: reliable / credible information",
                    grammarPattern: "be reliable / a reliable + noun",
                    registerTag: "Natural / Formal [N/W]",
                    writingExampleSentence: "Researchers must rely on reliable data to support their conclusions.",
                    writingExampleTranslation: "Các nhà nghiên cứu phải dựa vào dữ liệu đáng tin cậy để chứng minh kết luận.",
                    senseIdentifier: "reliable.adj.1",
                    contextualExamplesByTopic: [
                        "công việc": TopicExample(
                            sentence: "We need a reliable supplier.",
                            translation: "Chúng tôi cần một nhà cung cấp đáng tin cậy."
                        ),
                        "work": TopicExample(
                            sentence: "We need a reliable supplier.",
                            translation: "Chúng tôi cần một nhà cung cấp đáng tin cậy."
                        ),
                        "business": TopicExample(
                            sentence: "We need a reliable supplier.",
                            translation: "Chúng tôi cần một nhà cung cấp đáng tin cậy."
                        ),
                        "toeic": TopicExample(
                            sentence: "We need a reliable supplier.",
                            translation: "Chúng tôi cần một nhà cung cấp đáng tin cậy."
                        ),
                        "công nghệ thông tin": TopicExample(
                            sentence: "The application needs a reliable network connection.",
                            translation: "Ứng dụng cần một kết nối mạng đáng tin cậy."
                        ),
                        "công nghệ": TopicExample(
                            sentence: "The application needs a reliable network connection.",
                            translation: "Ứng dụng cần một kết nối mạng đáng tin cậy."
                        ),
                        "technology": TopicExample(
                            sentence: "The application needs a reliable network connection.",
                            translation: "Ứng dụng cần một kết nối mạng đáng tin cậy."
                        ),
                        "ielts": TopicExample(
                            sentence: "Students must cite reliable sources in academic essays.",
                            translation: "Học sinh phải trích dẫn các nguồn đáng tin cậy trong bài luận học thuật."
                        ),
                        "education": TopicExample(
                            sentence: "Students must cite reliable sources in academic essays.",
                            translation: "Học sinh phải trích dẫn các nguồn đáng tin cậy trong bài luận học thuật."
                        )
                    ]
                )
            ],
            "hello": [
                WordSenseSuggestion(
                    partOfSpeech: "interjection",
                    ipa: "/həˈləʊ/",
                    vietnameseMeaning: "xin chào",
                    cefrLevel: "A1",
                    explanation: "Được sử dụng khi gặp gỡ hoặc chào hỏi ai đó một cách lịch sự.",
                    exampleSentence: "Hello, nice to meet you!",
                    exampleTranslation: "Xin chào, rất vui được gặp bạn!",
                    collocations: ["say hello", "hello everyone"],
                    grammarPattern: "say hello to + person",
                    registerTag: "Basic [B]",
                    senseIdentifier: "hello.interj.1"
                )
            ],
            "furniture": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ˈfɜː.nɪ.tʃər/",
                    vietnameseMeaning: "đồ nội thất",
                    cefrLevel: "A2",
                    explanation: "Các vật dụng lớn như bàn, ghế, giường, tủ được đặt trong nhà hoặc văn phòng để phục vụ sinh hoạt.",
                    exampleSentence: "The sunny apartment came with solid oak furniture.",
                    exampleTranslation: "Căn hộ đầy nắng được trang bị đồ nội thất bằng gỗ sồi chắc chắn.",
                    collocations: ["a piece of furniture", "wooden furniture", "office furniture"],
                    commonMistakeTip: "Không dùng: a furniture / many furnitures → Nên dùng: a piece of furniture / some furniture (danh từ không đếm được)",
                    grammarPattern: "a piece of furniture (uncountable)",
                    registerTag: "Basic / Natural [B/N]",
                    senseIdentifier: "furniture.noun.1"
                )
            ],
            "balcony": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ˈbæl.kə.ni/",
                    vietnameseMeaning: "ban công",
                    cefrLevel: "B1",
                    explanation: "Phần sàn nhô ra ngoài tường tầng lầu của một tòa nhà, có lan can bao quanh.",
                    exampleSentence: "We enjoyed breakfast on the sunny balcony.",
                    exampleTranslation: "Chúng tôi thưởng thức bữa sáng trên ban công đầy nắng.",
                    collocations: ["on the balcony", "private balcony"],
                    grammarPattern: "on the balcony",
                    registerTag: "Natural [N]",
                    senseIdentifier: "balcony.noun.1"
                )
            ],
            "disease": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/dɪˈziːz/",
                    vietnameseMeaning: "căn bệnh, bệnh tật",
                    cefrLevel: "B1",
                    explanation: "Tình trạng rối loạn sức khỏe của cơ thể hoặc một cơ quan do nhiễm trùng hoặc nguyên nhân y khoa.",
                    exampleSentence: "Regular exercise helps prevent heart disease.",
                    exampleTranslation: "Tập thể dục đều đặn giúp ngăn ngừa bệnh tim.",
                    collocations: ["prevent disease", "heart disease", "treat a disease"],
                    commonMistakeTip: "Không dùng: cure disease (quá hẹp) hoặc hurt disease → Nên dùng: prevent / treat a disease",
                    grammarPattern: "prevent / suffer from + disease",
                    registerTag: "Natural / Formal [N/W]",
                    senseIdentifier: "disease.noun.1"
                )
            ],
            "appointment": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/əˈpɔɪnt.mənt/",
                    vietnameseMeaning: "cuộc hẹn",
                    cefrLevel: "B1",
                    explanation: "Sự sắp xếp chính thức để gặp ai đó vào một thời gian và địa điểm cụ thể (như gặp bác sĩ hoặc đối tác).",
                    exampleSentence: "I have a dental appointment at three o'clock.",
                    exampleTranslation: "Tôi có một cuộc hẹn khám răng lúc ba giờ.",
                    collocations: ["make an appointment", "keep an appointment", "cancel an appointment"],
                    commonMistakeTip: "Không dùng: take an appointment → Nên dùng: make / book an appointment",
                    grammarPattern: "make / have an appointment with + person",
                    registerTag: "Natural [N]",
                    senseIdentifier: "appointment.noun.1"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/əˈpɔɪnt.mənt/",
                    vietnameseMeaning: "sự bổ nhiệm chức vụ",
                    cefrLevel: "B2",
                    explanation: "Hành động chính thức chọn và giao một chức vụ hoặc công việc cho ai đó.",
                    exampleSentence: "Her appointment as project director was announced today.",
                    exampleTranslation: "Việc bổ nhiệm cô ấy làm giám đốc dự án được công bố hôm nay.",
                    collocations: ["appointment as + role", "official appointment"],
                    grammarPattern: "appointment as + title / position",
                    registerTag: "Writing / Formal [W/F]",
                    senseIdentifier: "appointment.noun.2"
                )
            ],
            "book": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/bʊk/",
                    vietnameseMeaning: "quyển sách",
                    cefrLevel: "A1",
                    explanation: "Tác phẩm in hoặc viết gồm nhiều trang ghép lại với nhau.",
                    exampleSentence: "The library lent me a rare book on astronomy.",
                    exampleTranslation: "Thư viện đã cho tôi mượn một cuốn sách quý về thiên văn học.",
                    collocations: ["read a book", "reference book", "borrow a book"],
                    grammarPattern: "read / publish a book about + topic",
                    registerTag: "Basic [B]",
                    senseIdentifier: "book.noun.1"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/bʊk/",
                    vietnameseMeaning: "đặt chỗ trước",
                    cefrLevel: "A2",
                    explanation: "Đăng ký giữ chỗ trước cho phòng khách sạn, vé máy bay hoặc bàn ăn.",
                    exampleSentence: "We should book our flight tickets early.",
                    exampleTranslation: "Chúng ta nên đặt vé máy bay sớm.",
                    collocations: ["book a flight", "book a table", "book in advance"],
                    commonMistakeTip: "Không dùng: book a room in advance before → Nên dùng: book a room in advance",
                    grammarPattern: "book + room/flight/table + in advance",
                    registerTag: "Natural [N]",
                    senseIdentifier: "book.verb.1"
                )
            ],
            "design": [
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/dɪˈzaɪn/",
                    vietnameseMeaning: "thiết kế",
                    cefrLevel: "A2",
                    explanation: "Lên bản vẽ và kế hoạch tạo hình, cấu trúc cho một sản phẩm hoặc công trình.",
                    exampleSentence: "Architects carefully design each bridge for coastal storms.",
                    exampleTranslation: "Các kiến trúc sư thiết kế cẩn thận từng cây cầu để chống bão ven biển.",
                    collocations: ["design a product", "designed for + purpose"],
                    grammarPattern: "design + noun / be designed to + V",
                    registerTag: "Natural [N]",
                    senseIdentifier: "design.verb.1"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/dɪˈzaɪn/",
                    vietnameseMeaning: "bản thiết kế, kiểu dáng",
                    cefrLevel: "A2",
                    explanation: "Bố cục, hình thức hoặc bản phác thảo cấu tạo của một vật.",
                    exampleSentence: "The interior design of the apartment is minimalist.",
                    exampleTranslation: "Thiết kế nội thất của căn hộ mang phong cách tối giản.",
                    collocations: ["interior design", "modern design"],
                    grammarPattern: "the design of + noun",
                    registerTag: "Natural [N]",
                    senseIdentifier: "design.noun.1"
                )
            ],
            "bank": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/bæŋk/",
                    vietnameseMeaning: "ngân hàng",
                    cefrLevel: "A1",
                    explanation: "Tổ chức tài chính nhận tiền gửi, thanh toán và cấp khoản vay cho cá nhân hoặc doanh nghiệp.",
                    exampleSentence: "Our local bank extended Friday opening hours for working commuters.",
                    exampleTranslation: "Ngân hàng địa phương của chúng tôi đã kéo dài giờ mở cửa thứ Sáu cho người đi làm.",
                    collocations: ["central bank", "bank account", "online bank"],
                    grammarPattern: "open a bank account / borrow from a bank",
                    registerTag: "Basic [B]",
                    senseIdentifier: "bank.noun.money"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/bæŋk/",
                    vietnameseMeaning: "bờ sông",
                    cefrLevel: "B1",
                    explanation: "Phần đất dốc hoặc bãi cỏ nằm dọc hai bên dòng sông hoặc con suối.",
                    exampleSentence: "Tall willow trees grow along the muddy bank of the river.",
                    exampleTranslation: "Những hàng liễu cao mọc dọc theo bờ sông đầy phù sa.",
                    collocations: ["river bank", "muddy bank", "along the bank"],
                    grammarPattern: "on/along the bank of the river",
                    registerTag: "Natural [N]",
                    senseIdentifier: "bank.noun.river"
                )
            ],
            "bill": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/bɪl/",
                    vietnameseMeaning: "hóa đơn thanh toán",
                    cefrLevel: "A1",
                    explanation: "Giấy hoặc chứng từ ghi số tiền cần trả cho bữa ăn, điện nước hoặc dịch vụ.",
                    exampleSentence: "Splitting the restaurant bill equally saved our large group several minutes.",
                    exampleTranslation: "Chia đều hóa đơn nhà hàng giúp nhóm đông của chúng tôi tiết kiệm khá nhiều thời gian.",
                    collocations: ["pay a bill", "electricity bill", "split the bill"],
                    grammarPattern: "pay / settle / split the bill",
                    registerTag: "Basic [B]",
                    senseIdentifier: "bill.noun.payment"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/bɪl/",
                    vietnameseMeaning: "dự luật",
                    cefrLevel: "B2",
                    explanation: "Văn bản đề xuất luật mới đang được quốc hội thảo luận trước khi biểu quyết thông qua.",
                    exampleSentence: "Lawmakers debated the clean-air bill until late Thursday evening.",
                    exampleTranslation: "Các nhà lập pháp đã tranh luận về dự luật không khí sạch tới tối muộn thứ Năm.",
                    collocations: ["pass a bill", "housing bill", "debate a bill"],
                    grammarPattern: "pass / amend / reject a bill",
                    registerTag: "Writing / Formal [W/F]",
                    senseIdentifier: "bill.noun.law"
                )
            ],
            "share": [
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/ʃeər/",
                    vietnameseMeaning: "chia sẻ, dùng chung",
                    cefrLevel: "A1",
                    explanation: "Cùng sử dụng tài nguyên, không gian hoặc trao đổi thông tin với người khác.",
                    exampleSentence: "Commuters share electric scooters across the river bridge every weekday.",
                    exampleTranslation: "Người đi làm dùng chung xe trượt điện qua cầu bắc ngang sông mỗi ngày trong tuần.",
                    collocations: ["share data", "share expenses", "share a flat"],
                    grammarPattern: "share + noun + with sb",
                    registerTag: "Basic [B]",
                    senseIdentifier: "share.verb.1"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ʃeər/",
                    vietnameseMeaning: "thị phần, cổ phần, phần chia",
                    cefrLevel: "B1",
                    explanation: "Một tỷ lệ hoặc phần sở hữu thuộc về ai đó trong tổng thể hoặc công ty.",
                    exampleSentence: "Solar farms now generate a growing share of regional daytime electricity.",
                    exampleTranslation: "Các trang trại điện mặt trời hiện tạo ra tỷ trọng ngày càng tăng trong sản lượng điện ban ngày.",
                    collocations: ["market share", "equal share", "growing share"],
                    grammarPattern: "a large/growing share of + noun",
                    registerTag: "Natural / Formal [N/W]",
                    senseIdentifier: "share.noun.1"
                )
            ],
            "address": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/əˈdres/",
                    vietnameseMeaning: "địa chỉ",
                    cefrLevel: "A1",
                    explanation: "Thông tin số nhà, tên đường, thành phố hoặc hòm thư nơi ở và nhận thư từ.",
                    exampleSentence: "Double-check your postal address before confirming the textbook delivery.",
                    exampleTranslation: "Hãy kiểm tra kỹ địa chỉ bưu điện trước khi xác nhận đơn giao giáo trình.",
                    collocations: ["home address", "email address", "return address"],
                    grammarPattern: "update / confirm your address",
                    registerTag: "Basic [B]",
                    senseIdentifier: "address.noun.1"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/əˈdres/",
                    vietnameseMeaning: "giải quyết, xử lý vấn đề",
                    cefrLevel: "B2",
                    explanation: "Trực tiếp bắt tay tìm hướng khắc phục một vấn đề hoặc mối bận tâm quan trọng.",
                    exampleSentence: "Mayors must address affordable housing shortages before suburban sprawl worsens.",
                    exampleTranslation: "Các thị trưởng cần giải quyết tình trạng thiếu nhà ở giá phải chăng trước khi đô thị lan rộng hơn.",
                    collocations: ["address a problem", "address concerns", "address inequality"],
                    grammarPattern: "address + issue/shortage/concern",
                    registerTag: "Writing / Formal [W/F]",
                    senseIdentifier: "address.verb.1"
                )
            ],
            "yield": [
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/jiːld/",
                    vietnameseMeaning: "mang lại kết quả, nhường đường",
                    cefrLevel: "B2",
                    explanation: "Tạo ra thành quả/lợi ích sau một quá trình, hoặc nhường quyền ưu tiên khi di chuyển.",
                    exampleSentence: "Long-term soil restoration can yield healthier grain harvests without extra chemicals.",
                    exampleTranslation: "Phục hồi đất dài hạn có thể mang lại vụ mùa ngũ cốc khỏe mạnh hơn mà không cần thêm hóa chất.",
                    collocations: ["yield results", "yield evidence", "yield to traffic"],
                    grammarPattern: "yield + results / yield to + noun",
                    registerTag: "Writing / Formal [W/F]",
                    senseIdentifier: "yield.verb.1"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/jiːld/",
                    vietnameseMeaning: "sản lượng, lợi suất",
                    cefrLevel: "C1",
                    explanation: "Tổng lượng nông sản thu hoạch được hoặc tỷ suất sinh lợi của một khoản đầu tư.",
                    exampleSentence: "Drip irrigation raised average tomato yield per hectare despite dry summer winds.",
                    exampleTranslation: "Tưới nhỏ giọt giúp tăng sản lượng cà chua trung bình mỗi héc-ta dù gió hè khô hạn.",
                    collocations: ["crop yield", "annual yield", "high yield"],
                    grammarPattern: "boost / raise + yield per hectare",
                    registerTag: "Writing / Formal [W/F]",
                    senseIdentifier: "yield.noun.1"
                )
            ],
            "shift": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ʃɪft/",
                    vietnameseMeaning: "ca làm việc, sự chuyển dịch",
                    cefrLevel: "B1",
                    explanation: "Khung giờ làm việc luân phiên trong ngày hoặc sự thay đổi rõ nét về xu hướng.",
                    exampleSentence: "Paramedics completed a twelve-hour night shift before handing over patient logs.",
                    exampleTranslation: "Nhân viên cấp cứu hoàn tất ca trực đêm mười hai tiếng trước khi bàn giao sổ bệnh nhân.",
                    collocations: ["night shift", "cultural shift", "work shifts"],
                    grammarPattern: "work a shift / gradual shift from A to B",
                    registerTag: "Natural [N]",
                    senseIdentifier: "shift.noun.1"
                ),
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/ʃɪft/",
                    vietnameseMeaning: "chuyển đổi, dịch chuyển",
                    cefrLevel: "B2",
                    explanation: "Thay đổi vị trí, hướng đi hoặc trọng tâm từ trạng thái này sang trạng thái khác.",
                    exampleSentence: "New reading tools shift learner focus from passive recognition to active recall.",
                    exampleTranslation: "Công cụ học mới chuyển trọng tâm người học từ nhận diện thụ động sang tự nhớ chủ động.",
                    collocations: ["shift focus", "shift priorities", "shift away from"],
                    grammarPattern: "shift + focus/policy + from A to B",
                    registerTag: "Natural / Formal [N/W]",
                    senseIdentifier: "shift.verb.1"
                )
            ],
            "improve": [
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/ɪmˈpruːv/",
                    vietnameseMeaning: "cải thiện",
                    cefrLevel: "B1",
                    explanation: "Làm cho một kỹ năng, chất lượng hoặc tình trạng trở nên tốt hơn trước.",
                    exampleSentence: "Daily reading helps improve your vocabulary.",
                    exampleTranslation: "Đọc sách hằng ngày giúp cải thiện vốn từ vựng của bạn.",
                    collocations: ["improve efficiency", "improve performance", "significantly improve"],
                    commonMistakeTip: "Không dùng: improve up your English → Nên dùng: improve your English (không thêm up)",
                    grammarPattern: "improve + noun / improve significantly",
                    registerTag: "Natural / Formal [N/W]",
                    senseIdentifier: "improve.verb.1"
                )
            ],
            "efficient": [
                WordSenseSuggestion(
                    partOfSpeech: "adjective",
                    ipa: "/ɪˈfɪʃ.ənt/",
                    vietnameseMeaning: "hiệu quả, tối ưu nguồn lực",
                    cefrLevel: "B1",
                    explanation: "Hoạt động tốt và đạt kết quả cao mà không lãng phí thời gian, tiền bạc hay công sức.",
                    exampleSentence: "This is an efficient way to organize files.",
                    exampleTranslation: "Đây là một cách hiệu quả để sắp xếp tệp tin.",
                    collocations: ["energy efficient", "cost-efficient", "highly efficient"],
                    grammarPattern: "an efficient way to + V",
                    registerTag: "Natural / Formal [N/W]",
                    senseIdentifier: "efficient.adj.1"
                )
            ],
            "opportunity": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ˌɒp.əˈtʃuː.nə.ti/",
                    vietnameseMeaning: "cơ hội",
                    cefrLevel: "B1",
                    explanation: "Thời điểm hoặc hoàn cảnh thuận lợi để làm điều gì đó hoặc phát triển.",
                    exampleSentence: "She took the opportunity to study abroad.",
                    exampleTranslation: "Cô ấy đã nắm lấy cơ hội đi du học.",
                    collocations: ["seize an opportunity", "miss an opportunity", "career opportunity"],
                    grammarPattern: "take / miss an opportunity to + V",
                    registerTag: "Natural [N]",
                    senseIdentifier: "opportunity.noun.1"
                )
            ],
            "sustainable": [
                WordSenseSuggestion(
                    partOfSpeech: "adjective",
                    ipa: "/səˈsteɪ.nə.bəl/",
                    vietnameseMeaning: "bền vững",
                    cefrLevel: "B2",
                    explanation: "Có thể duy trì ổn định lâu dài mà không làm cạn kiệt tài nguyên hoặc gây hại môi trường.",
                    exampleSentence: "Companies are investing in sustainable energy solutions.",
                    exampleTranslation: "Các công ty đang đầu tư vào các giải pháp năng lượng bền vững.",
                    collocations: ["sustainable growth", "sustainable energy", "environmentally sustainable"],
                    grammarPattern: "sustainable + growth/development/solution",
                    registerTag: "Writing / Formal [W/F]",
                    writingExampleSentence: "Long-term economic policy must prioritize sustainable development.",
                    writingExampleTranslation: "Chính sách kinh tế dài hạn phải ưu tiên phát triển bền vững.",
                    senseIdentifier: "sustainable.adj.1"
                )
            ],
            "deadline": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ˈded.laɪn/",
                    vietnameseMeaning: "hạn chót",
                    cefrLevel: "B1",
                    explanation: "Thời điểm cuối cùng mà một công việc hoặc bài nộp phải được hoàn tất.",
                    exampleSentence: "The team worked overtime to meet the project deadline.",
                    exampleTranslation: "Nhóm đã làm thêm giờ để kịp hạn chót của dự án.",
                    collocations: ["meet a deadline", "tight deadline", "extend a deadline"],
                    commonMistakeTip: "Không dùng: catch the deadline / finish deadline → Nên dùng: meet a deadline (kịp hạn) / miss a deadline (trễ hạn)",
                    grammarPattern: "meet / miss / extend a deadline",
                    registerTag: "Natural [N]",
                    senseIdentifier: "deadline.noun.1"
                )
            ],
            "stress": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/stres/",
                    vietnameseMeaning: "căng thẳng, áp lực",
                    cefrLevel: "B1",
                    explanation: "Trạng thái lo âu hoặc mệt mỏi tinh thần khi đối mặt với áp lực công việc hoặc cuộc sống.",
                    exampleSentence: "Short breaks help employees manage workplace stress.",
                    exampleTranslation: "Những khoảng nghỉ ngắn giúp nhân viên kiểm soát căng thẳng nơi làm việc.",
                    collocations: ["manage stress", "relieve stress", "under a lot of stress"],
                    commonMistakeTip: "Không dùng: solve stress → Nên dùng: manage / relieve / reduce stress (theo studyVocab VN Trap)",
                    grammarPattern: "reduce / relieve / suffer from stress",
                    registerTag: "Natural [N]",
                    senseIdentifier: "stress.noun.1"
                )
            ],
            "affect": [
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/əˈfekt/",
                    vietnameseMeaning: "ảnh hưởng, tác động đến",
                    cefrLevel: "B1",
                    explanation: "Tạo ra sự thay đổi hoặc tác động trực tiếp đến một người hay sự việc.",
                    exampleSentence: "Poor sleep can directly affect your concentration.",
                    exampleTranslation: "Ngủ kém có thể ảnh hưởng trực tiếp đến khả năng tập trung của bạn.",
                    collocations: ["directly affect", "seriously affect", "have an impact on"],
                    commonMistakeTip: "Không dùng: affect to health → Nên dùng: affect health (ngoại động từ đi thẳng với tân ngữ)",
                    grammarPattern: "affect + noun (không dùng giới từ to)",
                    registerTag: "Natural / Formal [N/W]",
                    senseIdentifier: "affect.verb.1"
                )
            ],
            "advice": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ədˈvaɪs/",
                    vietnameseMeaning: "lời khuyên",
                    cefrLevel: "A2",
                    explanation: "Ý kiến hoặc gợi ý nhằm giúp ai đó đưa ra quyết định đúng đắn.",
                    exampleSentence: "She gave me a useful piece of advice before the interview.",
                    exampleTranslation: "Cô ấy đã cho tôi một lời khuyên hữu ích trước buổi phỏng vấn.",
                    collocations: ["a piece of advice", "give advice", "follow advice"],
                    commonMistakeTip: "Không dùng: an advice / many advices → Nên dùng: a piece of advice / some advice (danh từ không đếm được)",
                    grammarPattern: "give / follow + advice (uncountable)",
                    registerTag: "Basic / Natural [B/N]",
                    senseIdentifier: "advice.noun.1"
                )
            ],
            "analyze": [
                WordSenseSuggestion(
                    partOfSpeech: "verb",
                    ipa: "/ˈæn.əl.aɪz/",
                    vietnameseMeaning: "phân tích",
                    cefrLevel: "B2",
                    explanation: "Xem xét chi tiết cấu trúc hoặc dữ liệu để hiểu rõ nguyên nhân và xu hướng.",
                    exampleSentence: "We need to analyze the data carefully before deciding.",
                    exampleTranslation: "Chúng ta cần phân tích dữ liệu cẩn thận trước khi quyết định.",
                    collocations: ["analyze data", "analyze trends", "in-depth analysis"],
                    grammarPattern: "analyze + data/results/impact",
                    registerTag: "Writing / Formal [W/F]",
                    writingExampleSentence: "This study analyzes consumer behavior across three regional markets.",
                    writingExampleTranslation: "Nghiên cứu này phân tích hành vi người tiêu dùng tại ba thị trường khu vực.",
                    senseIdentifier: "analyze.verb.1"
                )
            ],
            "hypothesis": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/haɪˈpɒθ.ə.sɪs/",
                    vietnameseMeaning: "giả thuyết",
                    cefrLevel: "B2",
                    explanation: "Lời giải thích tạm thời được đề xuất để kiểm chứng bằng thực nghiệm hoặc dữ liệu.",
                    exampleSentence: "The researchers conducted experiments to test their hypothesis.",
                    exampleTranslation: "Các nhà nghiên cứu đã thực hiện thí nghiệm để kiểm chứng giả thuyết của họ.",
                    collocations: ["test a hypothesis", "support a hypothesis", "working hypothesis"],
                    grammarPattern: "test / prove / reject a hypothesis",
                    registerTag: "Writing / Formal [W/F]",
                    senseIdentifier: "hypothesis.noun.1"
                )
            ],
            "invoice": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ˈɪn.vɔɪs/",
                    vietnameseMeaning: "hóa đơn",
                    cefrLevel: "B2",
                    explanation: "Chứng từ thương mại liệt kê hàng hóa hoặc dịch vụ đã cung cấp cùng số tiền cần thanh toán.",
                    exampleSentence: "Please attach the invoice to the expense report.",
                    exampleTranslation: "Vui lòng đính kèm hóa đơn vào báo cáo chi phí.",
                    collocations: ["issue an invoice", "pay an invoice", "overdue invoice"],
                    grammarPattern: "issue / settle / attach an invoice",
                    registerTag: "Formal [W/F]",
                    senseIdentifier: "invoice.noun.1"
                )
            ],
            "car": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/kɑːr/",
                    vietnameseMeaning: "xe ô tô",
                    cefrLevel: "A1",
                    explanation: "Phương tiện giao thông đường bộ có bốn bánh và động cơ chở người.",
                    exampleSentence: "We rented a reliable car for our mountain trip.",
                    exampleTranslation: "Chúng tôi đã thuê một chiếc xe ô tô đáng tin cậy cho chuyến đi núi.",
                    collocations: ["drive a car", "electric car", "rent a car"],
                    grammarPattern: "drive / go by car",
                    registerTag: "Basic [B]",
                    senseIdentifier: "car.noun.1"
                )
            ],
            "house": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/haʊs/",
                    vietnameseMeaning: "ngôi nhà",
                    cefrLevel: "A1",
                    explanation: "Công trình xây dựng dùng làm nơi ở cho một gia đình.",
                    exampleSentence: "Our grandparents built that brick house fifty years ago.",
                    exampleTranslation: "Ông bà chúng tôi đã xây ngôi nhà gạch đó cách đây năm mươi năm.",
                    collocations: ["family house", "rent a house", "clean the house"],
                    grammarPattern: "live in a house",
                    registerTag: "Basic [B]",
                    senseIdentifier: "house.noun.1"
                )
            ],
            "water": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ˈwɔː.tər/",
                    vietnameseMeaning: "nước",
                    cefrLevel: "A1",
                    explanation: "Chất lỏng trong suốt không màu, không mùi, thiết yếu cho sự sống.",
                    exampleSentence: "Hikers carried extra bottles of cold water across the ridge.",
                    exampleTranslation: "Những người đi bộ đường dài mang thêm nhiều chai nước mát qua sườn núi.",
                    collocations: ["drink water", "fresh water", "a bottle of water"],
                    grammarPattern: "a glass/bottle of water (uncountable)",
                    registerTag: "Basic [B]",
                    senseIdentifier: "water.noun.1"
                )
            ],
            "apple": [
                WordSenseSuggestion(
                    partOfSpeech: "noun",
                    ipa: "/ˈæp.əl/",
                    vietnameseMeaning: "quả táo",
                    cefrLevel: "A1",
                    explanation: "Loại quả tròn có vỏ đỏ, xanh hoặc vàng, thịt giòn và vị ngọt mát.",
                    exampleSentence: "She packed a crisp green apple inside her lunchbox.",
                    exampleTranslation: "Cô ấy xếp một quả táo xanh giòn vào hộp cơm trưa.",
                    collocations: ["fresh apple", "green apple", "apple juice"],
                    grammarPattern: "eat an apple",
                    registerTag: "Basic [B]",
                    senseIdentifier: "apple.noun.1"
                )
            ]
        ]

        if let matched = curatedMultiSenseDictionary[key] {
            return matched
        }

        if let sample = (sampleWords + extendedCatalogWords).first(where: { $0.word.lowercased() == key }) {
            let cefr = defaultCEFR(forSampleWord: sample.word)
            return [
                WordSenseSuggestion(
                    partOfSpeech: sample.partOfSpeech,
                    ipa: sample.ipa,
                    vietnameseMeaning: sample.vietnameseMeaning,
                    cefrLevel: cefr,
                    explanation: "Thuộc chủ đề \(sample.topicName): \(sample.exampleTranslation)",
                    exampleSentence: sample.exampleSentence,
                    exampleTranslation: sample.exampleTranslation,
                    senseIdentifier: "\(key).\(sample.partOfSpeech.lowercased()).1"
                )
            ]
        }

        // Từ chưa có trong từ điển dựng sẵn: KHÔNG bịa IPA, CEFR, collocations hay VN Trap (TC21)
        return [
            WordSenseSuggestion(
                partOfSpeech: key.contains(" ") ? "phrase" : "noun",
                ipa: "",
                vietnameseMeaning: "Nghĩa của \"\(term)\"",
                cefrLevel: nil,
                explanation: "Được sử dụng trong ngữ cảnh giao tiếp hoặc văn bản liên quan đến \(term).",
                exampleSentence: "This example illustrates how to use \(term) in context.",
                exampleTranslation: "Ví dụ này minh họa cách dùng \(term) trong ngữ cảnh.",
                collocations: [],
                commonMistakeTip: nil
            )
        ]
    }

    /// Trả về ví dụ phù hợp với ngữ cảnh Collection / Topic hiện tại cho một từ (V19.0 §6, TC18)
    public static func contextualExample(
        for word: VocabularyWord,
        preferredCollectionName: String? = nil
    ) -> TopicExample {
        let senses = builtInSenses(for: word.word)
        let matchedSense = senses.first(where: {
            if let sid = word.senseIdentifier, !sid.isEmpty {
                return $0.senseIdentifier == sid
            }
            return $0.partOfSpeech.caseInsensitiveCompare(word.partOfSpeech) == .orderedSame
        }) ?? senses.first

        var topicCandidates: [String] = []
        if let preferredCollectionName, !preferredCollectionName.isEmpty {
            topicCandidates.append(preferredCollectionName)
        }
        topicCandidates.append(contentsOf: word.topics.map(\.name))
        topicCandidates.append(contentsOf: word.topicTags)

        if let sense = matchedSense,
           let contextual = sense.contextualExample(forTopics: topicCandidates),
           word.exampleSentence.isEmpty
            || word.exampleSentence == sense.exampleSentence
            || sense.contextualExamplesByTopic.values.contains(where: { $0.sentence == word.exampleSentence }) {
            return contextual
        }

        return TopicExample(
            sentence: word.exampleSentence,
            translation: word.exampleTranslation
        )
    }

    public static func defaultCEFR(forSampleWord word: String) -> String? {
        switch word.lowercased() {
        case "car", "house", "apple", "water", "book", "teacher", "student":
            return "A1"
        case "computer", "hospital", "medicine", "building", "design", "travel", "furniture", "hairdryer":
            return "A2"
        case "architect", "efficient", "improve", "achieve", "opportunity", "journey", "conversation", "express", "strategy", "symptom", "nutrition", "deadline", "agenda", "reliable", "stress", "affect":
            return "B1"
        case "clarify", "negotiate", "revenue", "sustainable", "significant", "perspective", "algorithm", "database", "analyze", "hypothesis", "criterion", "invoice":
            return "B2"
        default:
            return nil
        }
    }

    /// Lưu hàng loạt danh sách từ đã tra cứu vào một Collection (chống trùng lặp, chọn ví dụ theo Collection & lưu đủ 6 lớp — §5.4, §6 V19.0)
    @discardableResult
    public static func saveBulkSuggestions(
        _ items: [BulkWordSuggestionItem],
        to collection: VocabularyTopic?,
        topicTags: [String],
        context: ModelContext
    ) -> [VocabularyWord] {
        let existingWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        var existingMap = Dictionary(grouping: existingWords, by: { $0.word.lowercased() })
        var savedWords: [VocabularyWord] = []
        let contextTopics = ([collection?.name].compactMap { $0 }) + topicTags

        for item in items where item.isIncludedForSave {
            let trimmedTerm = item.term.trimmingCharacters(in: .whitespacesAndNewlines)
            let sense = item.activeSense
            let trimmedMeaning = sense.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedTerm.isEmpty, !trimmedMeaning.isEmpty else { continue }

            let key = trimmedTerm.lowercased()
            let contextual = sense.contextualExample(forTopics: contextTopics)
            let chosenExample = contextual?.sentence ?? sense.exampleSentence
            let chosenTranslation = contextual?.translation ?? sense.exampleTranslation

            // Tìm bản ghi cùng nghĩa (tách riêng bản ghi khi khác từ loại hoặc khác nghĩa — hỗ trợ Multi-Sense hoàn chỉnh §12 & §20)
            let matchingExisting = existingMap[key]?.first(where: { candidate in
                MultiSenseCoordinator.matchesSense(
                    existing: candidate,
                    term: trimmedTerm,
                    partOfSpeech: sense.partOfSpeech,
                    vietnameseMeaning: trimmedMeaning,
                    senseIdentifier: sense.senseIdentifier
                )
            })

            if let existing = matchingExisting {
                // Nếu từ đã tồn tại: liên kết vào Collection hiện tại và gộp Topic tags mà không nhân bản bản ghi từ
                if let collection, !existing.topics.contains(where: { $0.id == collection.id }) {
                    existing.topics.append(collection)
                }
                if existing.explanationText.isEmpty && !sense.explanation.isEmpty {
                    existing.explanationText = sense.explanation
                }
                if existing.cefrLevel == nil, let cefr = sense.cefrLevel {
                    existing.cefrLevel = cefr
                }
                if existing.collocations.isEmpty && !sense.collocations.isEmpty {
                    existing.collocations = sense.collocations
                }
                if existing.commonMistakeTip == nil, let tip = sense.commonMistakeTip {
                    existing.commonMistakeTip = tip
                }
                if existing.grammarPattern == nil, let pattern = sense.grammarPattern {
                    existing.grammarPattern = pattern
                }
                if existing.registerTag == nil, let register = sense.registerTag {
                    existing.registerTag = register
                }
                if existing.senseIdentifier == nil, let senseID = sense.senseIdentifier {
                    existing.senseIdentifier = senseID
                }
                let mergedTags = existing.topicTags + topicTags
                existing.topicTags = mergedTags
                savedWords.append(existing)
            } else {
                let newWord = VocabularyWord(
                    word: trimmedTerm,
                    partOfSpeech: sense.partOfSpeech,
                    ipa: sense.ipa,
                    vietnameseMeaning: trimmedMeaning,
                    englishDefinition: sense.explanation.isEmpty ? nil : sense.explanation,
                    exampleSentence: chosenExample,
                    exampleTranslation: chosenTranslation,
                    isFavorite: false,
                    learningStatusRaw: "new",
                    repetitionLevel: 0,
                    intervalDays: 0,
                    multipleChoicePassed: false,
                    writingPassed: false,
                    speakingPassed: false,
                    cefrLevel: sense.cefrLevel,
                    familiarizationStateRaw: FamiliarizationState.unseen.rawValue,
                    collocationsRaw: sense.collocations.prefix(3).joined(separator: "|"),
                    commonMistakeTip: sense.commonMistakeTip,
                    grammarPattern: sense.grammarPattern,
                    registerTag: sense.registerTag,
                    writingExampleSentence: sense.writingExampleSentence,
                    writingExampleTranslation: sense.writingExampleTranslation,
                    senseIdentifier: sense.senseIdentifier,
                    topics: collection.map { [$0] } ?? []
                )
                newWord.topicTags = topicTags
                context.insert(newWord)
                existingMap[key, default: []].append(newWord)
                savedWords.append(newWord)
            }
        }

        collection?.recalculateCachedSummary()
        try? context.save()
        return savedWords
    }
}

// MARK: - V30.0 Contextual Lesson Integration Helper (Cho bài học theo ngữ cảnh / nguồn PDF ngoài)

public struct ContextualLessonEntry: Sendable, Equatable {
    public let term: String
    public let partOfSpeech: String
    public let ipa: String
    public let ipaUK: String?
    public let ipaUS: String?
    public let ipaSource: String?
    public let vietnameseMeaning: String
    public let cefrLevel: String?
    public let exampleSentence: String
    public let exampleTranslation: String
    public let inSentenceExplanation: String
    public let usageComparisonNote: String?
    public let grammarPattern: String?
    public let collocations: [String]
    public let additionalExamples: [String]
    public let extraNotes: String?
    public let contextualPromptQuestion: String?
    public let contextualClozeSentence: String?
    public let contextualClozeAnswer: String?
    public let acceptedAnswers: [String]
    public let senseIdentifier: String?
    public let sourceFile: String?

    public init(
        term: String,
        partOfSpeech: String = "Cụm từ",
        ipa: String = "",
        ipaUK: String? = nil,
        ipaUS: String? = nil,
        ipaSource: String? = nil,
        vietnameseMeaning: String,
        cefrLevel: String? = nil,
        exampleSentence: String,
        exampleTranslation: String,
        inSentenceExplanation: String,
        usageComparisonNote: String? = nil,
        grammarPattern: String? = nil,
        collocations: [String] = [],
        additionalExamples: [String] = [],
        extraNotes: String? = nil,
        contextualPromptQuestion: String? = nil,
        contextualClozeSentence: String? = nil,
        contextualClozeAnswer: String? = nil,
        acceptedAnswers: [String] = [],
        senseIdentifier: String? = nil,
        sourceFile: String? = nil
    ) {
        self.term = term
        self.partOfSpeech = partOfSpeech
        self.ipa = ipa
        self.ipaUK = ipaUK
        self.ipaUS = ipaUS
        self.ipaSource = ipaSource
        self.vietnameseMeaning = vietnameseMeaning
        self.cefrLevel = cefrLevel
        self.exampleSentence = exampleSentence
        self.exampleTranslation = exampleTranslation
        self.inSentenceExplanation = inSentenceExplanation
        self.usageComparisonNote = usageComparisonNote
        self.grammarPattern = grammarPattern
        self.collocations = collocations
        self.additionalExamples = additionalExamples
        self.extraNotes = extraNotes
        self.contextualPromptQuestion = contextualPromptQuestion
        self.contextualClozeSentence = contextualClozeSentence
        self.contextualClozeAnswer = contextualClozeAnswer
        self.acceptedAnswers = acceptedAnswers
        self.senseIdentifier = senseIdentifier
        self.sourceFile = sourceFile
    }
}

public struct ContextualLessonIntegrationReport: Sendable, Equatable {
    public let targetCollectionID: UUID?
    public let targetCollectionName: String?
    public let insertedCount: Int
    public let updatedExistingCount: Int
    public let skippedMissingCollection: Bool
}

@MainActor
public enum ContextualLessonIntegrator {
    private static func compatiblePartOfSpeech(_ lhs: String, _ rhs: String) -> Bool {
        let l = lhs.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let r = rhs.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if l == r { return true }
        let phraseTags: Set<String> = ["phrase", "cụm từ", "cụm động từ", "verb phrase", "idiom"]
        return phraseTags.contains(l) && phraseTags.contains(r)
    }

    /// Tích hợp một bài học theo ngữ cảnh vào Collection phù hợp đang có sẵn (không tạo Collection mặc định mới trên Trang chủ):
    /// - Nếu tìm thấy thẻ cùng nghĩa/cách dùng: bổ sung ví dụ, giải thích `"Trong câu này"`, `"So sánh cách dùng"`, câu nhận diện/điền; giữ nguyên `id` và toàn bộ tiến độ.
    /// - Nếu là cụm mới: tạo `VocabularyWord` gắn vào Collection đó và chỉ gắn `cefrLevel` hợp lệ (`A1..C2`) khi có căn cứ.
    @discardableResult
    public static func integrate(
        entries: [ContextualLessonEntry],
        preferredCollectionNames: [String] = ["Communication", "Language & Communication"],
        context: ModelContext,
        now: Date = Date()
    ) -> ContextualLessonIntegrationReport {
        let allTopics = (try? context.fetch(FetchDescriptor<VocabularyTopic>())) ?? []
        let normalizedPrefs = preferredCollectionNames.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

        let matchingTopics = allTopics.filter { topic in
            let names = [topic.name, topic.originalTopicName ?? "", topic.displayTitle]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            return names.contains(where: { normalizedPrefs.contains($0) })
        }

        let targetCollection = matchingTopics.sorted { lhs, rhs in
            if lhs.isAddedToLibrary != rhs.isAddedToLibrary {
                return lhs.isAddedToLibrary && !rhs.isAddedToLibrary
            }
            let lPref = normalizedPrefs.firstIndex(where: {
                $0 == lhs.name.lowercased() || $0 == (lhs.originalTopicName ?? "").lowercased() || $0 == lhs.displayTitle.lowercased()
            }) ?? Int.max
            let rPref = normalizedPrefs.firstIndex(where: {
                $0 == rhs.name.lowercased() || $0 == (rhs.originalTopicName ?? "").lowercased() || $0 == rhs.displayTitle.lowercased()
            }) ?? Int.max
            if lPref != rPref { return lPref < rPref }
            return lhs.createdAt < rhs.createdAt
        }.first

        guard let targetCollection else {
            return ContextualLessonIntegrationReport(
                targetCollectionID: nil,
                targetCollectionName: nil,
                insertedCount: 0,
                updatedExistingCount: 0,
                skippedMissingCollection: true
            )
        }

        var existingWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        var inserted = 0
        var updated = 0

        for entry in entries {
            let cleanTerm = entry.term.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanMeaning = entry.vietnameseMeaning.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanTerm.isEmpty, !cleanMeaning.isEmpty else { continue }

            let strictCEFR = CEFRLevel.parseStrict(entry.cefrLevel)?.code

            let matchedExisting = existingWords.first { word in
                if let entrySense = entry.senseIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !entrySense.isEmpty,
                   word.senseIdentifier == entrySense {
                    return true
                }
                guard word.word.caseInsensitiveCompare(cleanTerm) == .orderedSame else { return false }
                let meaningOverlap = word.vietnameseMeaning.caseInsensitiveCompare(cleanMeaning) == .orderedSame
                    || word.vietnameseMeaning.localizedCaseInsensitiveContains(cleanMeaning)
                    || cleanMeaning.localizedCaseInsensitiveContains(word.vietnameseMeaning)
                let samePOS = compatiblePartOfSpeech(word.partOfSpeech, entry.partOfSpeech)
                return meaningOverlap && samePOS
            }

            if let existing = matchedExisting {
                var didMutate = false
                if !existing.topics.contains(where: { $0.id == targetCollection.id }) {
                    existing.topics.append(targetCollection)
                    didMutate = true
                }

                var candidateExtraExamples: [String] = []
                if existing.exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   !entry.exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    existing.exampleSentence = entry.exampleSentence
                    existing.exampleTranslation = entry.exampleTranslation
                    didMutate = true
                } else {
                    if existing.exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                       !entry.exampleTranslation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        existing.exampleTranslation = entry.exampleTranslation
                        didMutate = true
                    }
                    if !entry.exampleSentence.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        candidateExtraExamples.append(entry.exampleSentence)
                    }
                }
                candidateExtraExamples.append(contentsOf: entry.additionalExamples)

                var currentExtra = (existing.additionalExamplesRaw ?? "")
                    .components(separatedBy: "|")
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                var knownSentences = Set(existing.englishExamples.map { $0.lowercased() })
                var appendedExtras = false
                for rawExtra in candidateExtraExamples {
                    let cleanExtra = rawExtra.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !cleanExtra.isEmpty, knownSentences.insert(cleanExtra.lowercased()).inserted else { continue }
                    currentExtra.append(cleanExtra)
                    appendedExtras = true
                }
                if appendedExtras {
                    existing.additionalExamplesRaw = currentExtra.joined(separator: " | ")
                    didMutate = true
                }

                if (existing.senseIdentifier ?? "").isEmpty, let entrySense = entry.senseIdentifier, !entrySense.isEmpty {
                    existing.senseIdentifier = entrySense
                    didMutate = true
                }
                if (existing.inSentenceExplanation ?? "").isEmpty, !entry.inSentenceExplanation.isEmpty {
                    existing.inSentenceExplanation = entry.inSentenceExplanation
                    didMutate = true
                }
                if (existing.usageComparisonNote ?? "").isEmpty, let cmp = entry.usageComparisonNote, !cmp.isEmpty {
                    existing.usageComparisonNote = cmp
                    if (existing.commonMistakeTip ?? "").isEmpty {
                        existing.commonMistakeTip = cmp
                    }
                    didMutate = true
                }
                if (existing.contextualPromptQuestion ?? "").isEmpty, let prompt = entry.contextualPromptQuestion, !prompt.isEmpty {
                    existing.contextualPromptQuestion = prompt
                    didMutate = true
                }
                if (existing.contextualClozeSentence ?? "").isEmpty, let cloze = entry.contextualClozeSentence, !cloze.isEmpty {
                    existing.contextualClozeSentence = cloze
                    didMutate = true
                }
                if (existing.contextualClozeAnswer ?? "").isEmpty, let ans = entry.contextualClozeAnswer, !ans.isEmpty {
                    existing.contextualClozeAnswer = ans
                    didMutate = true
                }
                if (existing.acceptedAnswersRaw ?? "").isEmpty, !entry.acceptedAnswers.isEmpty {
                    existing.acceptedAnswersRaw = entry.acceptedAnswers.joined(separator: "|")
                    didMutate = true
                }
                if (existing.grammarPattern ?? "").isEmpty, let gp = entry.grammarPattern, !gp.isEmpty {
                    existing.grammarPattern = gp
                    existing.usagePattern = gp
                    didMutate = true
                }
                if (existing.englishDefinition ?? "").isEmpty, let notes = entry.extraNotes, !notes.isEmpty {
                    existing.englishDefinition = notes
                    didMutate = true
                }
                if existing.collocations.isEmpty && !entry.collocations.isEmpty {
                    existing.collocations = entry.collocations
                    didMutate = true
                }
                if existing.cefrLevel == nil, let strictCEFR {
                    existing.cefrLevel = strictCEFR
                    didMutate = true
                }
                if existing.ipa.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   !entry.ipa.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    existing.ipa = entry.ipa
                    didMutate = true
                }
                if (existing.ipaUK ?? "").isEmpty, let uk = entry.ipaUK, !uk.isEmpty {
                    existing.ipaUK = uk
                    didMutate = true
                }
                if (existing.ipaUS ?? "").isEmpty, let us = entry.ipaUS, !us.isEmpty {
                    existing.ipaUS = us
                    didMutate = true
                }
                if (existing.ipaSource ?? "").isEmpty, let src = entry.ipaSource, !src.isEmpty {
                    existing.ipaSource = src
                    didMutate = true
                }
                if didMutate {
                    updated += 1
                }
            } else {
                let extraRaw = entry.additionalExamples
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                let lexiconIPA = VerifiedIPALexicon.lookup(word: cleanTerm, partOfSpeech: entry.partOfSpeech)
                let ukVal = entry.ipaUK ?? lexiconIPA?.uk
                let usVal = entry.ipaUS ?? lexiconIPA?.us
                let srcVal = entry.ipaSource ?? lexiconIPA?.source
                let resolvedLegacyIPA: String
                if !entry.ipa.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    resolvedLegacyIPA = entry.ipa
                } else if let usVal, !usVal.isEmpty {
                    resolvedLegacyIPA = usVal
                } else if let ukVal, !ukVal.isEmpty {
                    resolvedLegacyIPA = ukVal
                } else {
                    resolvedLegacyIPA = ""
                }
                let newWord = VocabularyWord(
                    word: cleanTerm,
                    partOfSpeech: entry.partOfSpeech,
                    ipa: resolvedLegacyIPA,
                    vietnameseMeaning: cleanMeaning,
                    englishDefinition: entry.extraNotes,
                    exampleSentence: entry.exampleSentence,
                    exampleTranslation: entry.exampleTranslation,
                    learningStatusRaw: "new",
                    repetitionLevel: 0,
                    intervalDays: 0,
                    multipleChoicePassed: false,
                    writingPassed: false,
                    speakingPassed: false,
                    cefrLevel: strictCEFR,
                    familiarizationStateRaw: FamiliarizationState.unseen.rawValue,
                    collocationsRaw: entry.collocations.prefix(3).joined(separator: "|"),
                    commonMistakeTip: entry.usageComparisonNote,
                    grammarPattern: entry.grammarPattern,
                    senseIdentifier: entry.senseIdentifier,
                    usagePattern: entry.grammarPattern,
                    additionalExamplesRaw: extraRaw.isEmpty ? nil : extraRaw.joined(separator: " | "),
                    sourceName: "HuyForumContextualLesson",
                    sourceFile: entry.sourceFile,
                    memoryLevelRaw: WordMemoryLevel.newWord.rawValue,
                    inSentenceExplanation: entry.inSentenceExplanation,
                    usageComparisonNote: entry.usageComparisonNote,
                    acceptedAnswersRaw: entry.acceptedAnswers.isEmpty ? nil : entry.acceptedAnswers.joined(separator: "|"),
                    contextualPromptQuestion: entry.contextualPromptQuestion,
                    contextualClozeSentence: entry.contextualClozeSentence,
                    contextualClozeAnswer: entry.contextualClozeAnswer,
                    ipaUK: (ukVal?.isEmpty == false) ? ukVal : nil,
                    ipaUS: (usVal?.isEmpty == false) ? usVal : nil,
                    ipaSource: srcVal,
                    createdAt: now,
                    nextReviewAt: now,
                    topics: [targetCollection]
                )
                context.insert(newWord)
                existingWords.append(newWord)
                inserted += 1
            }
        }

        if inserted > 0 || updated > 0 {
            targetCollection.recalculateCachedSummary(now: now)
            try? context.save()
        }
        return ContextualLessonIntegrationReport(
            targetCollectionID: targetCollection.id,
            targetCollectionName: targetCollection.displayTitle,
            insertedCount: inserted,
            updatedExistingCount: updated,
            skippedMissingCollection: false
        )
    }
}

public extension SampleVocabularySeeder {
    /// Bài học thử tích hợp từ tài liệu `Huy_Forum_Vocabulary.pdf` — Nhóm "2. Thời gian và khả năng đáp ứng" (trang 4–5, bổ sung trang 14–15).
    /// Tài liệu PDF không chứa nhãn CEFR và dữ liệu hiện có trong repo cũng không gán CEFR cho 6 cụm này, nên `cefrLevel` để `nil` (không bịa CEFR).
    static let huyForumTimeAndAvailabilityEntries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "have time for",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Có thời gian cho việc gì",
            cefrLevel: nil,
            exampleSentence: "I have time for a short walk before work.",
            exampleTranslation: "Tôi có thời gian đi bộ một lát trước giờ làm.",
            inSentenceExplanation: "Trong câu này, have time for cho biết người nói có sẵn quỹ thời gian trống trước giờ làm.",
            usageComparisonNote: "Have time for cho biết người nói có sẵn thời gian; make time for nhấn mạnh việc chủ động thu xếp thời gian dù bận. Cũng có cấu trúc have time to + V.",
            grammarPattern: "have time for + danh từ; cũng có have time to + V",
            collocations: ["have time for a short walk", "have time for reading", "have time to rest"],
            contextualPromptQuestion: "Bạn đang có sẵn 15 phút trống trước giờ họp và muốn nói mình có thời gian uống nhanh một tách trà:",
            contextualClozeSentence: "My meeting starts at ten, so I [ ______ ] a quick cup of tea.",
            contextualClozeAnswer: "have time for",
            acceptedAnswers: [],
            senseIdentifier: "huyforum.s2.have-time-for",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "can afford",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Có đủ tiền hoặc nguồn lực để làm gì",
            cefrLevel: nil,
            exampleSentence: "I can't afford to replace my laptop yet.",
            exampleTranslation: "Tôi chưa đủ tiền thay máy tính.",
            inSentenceExplanation: "Trong câu mẫu này, can't afford to + V nói về khả năng tài chính (chưa đủ tiền để thay máy tính).",
            usageComparisonNote: "Afford thường nói về tiền, nhưng cũng diễn tả khả năng dành thời gian hoặc chấp nhận hệ quả (We can't afford to waste another week). Lưu ý lỗi thường gặp: dùng afford to + V (I can't afford to buy a new phone), không dùng afford buying.",
            grammarPattern: "can afford + danh từ / to + V",
            collocations: ["can't afford to replace", "can't afford to waste", "can afford to buy"],
            additionalExamples: [
                "We can't afford to waste another week.",
                "I can't afford to buy a new phone.",
                "I wanted to join the morning class, but I couldn't afford to lose a day's pay."
            ],
            extraNotes: "Nghĩa cụ thể phụ thuộc vào điều được nhắc đến trong câu (tiền, thời gian hoặc hệ quả). Mẫu động từ luôn là afford to + V.",
            contextualPromptQuestion: "Sau một thời gian tiết kiệm, bạn muốn nói mình đã đủ khả năng tài chính để mua chiếc máy tính mới:",
            contextualClozeSentence: "After saving for a year, we [ ______ ] to buy a new laptop.",
            contextualClozeAnswer: "can afford",
            acceptedAnswers: [],
            senseIdentifier: "huyforum.s2.can-afford",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "make time for",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Chủ động thu xếp thời gian cho việc gì",
            cefrLevel: nil,
            exampleSentence: "I make time for reading, even on busy days.",
            exampleTranslation: "Tôi vẫn dành thời gian đọc sách, kể cả những ngày bận.",
            inSentenceExplanation: "Trong câu này, make time for nhấn mạnh người nói chủ động ưu tiên và thu xếp thời gian đọc sách dù ngày rất bận.",
            usageComparisonNote: "Have time for chỉ nói có sẵn thời gian; make time for nhấn mạnh sự chủ động thu xếp và ưu tiên cho một việc dù lịch trình bận rộn.",
            grammarPattern: "make time for + danh từ",
            collocations: ["make time for reading", "make time for exercise", "make time for family"],
            contextualPromptQuestion: "Lịch làm việc tuần này rất dày, nhưng bạn vẫn chủ động thu xếp thời gian mỗi tối để tập thể dục:",
            contextualClozeSentence: "Even during a busy week, I always [ ______ ] a short workout.",
            contextualClozeAnswer: "make time for",
            acceptedAnswers: [],
            senseIdentifier: "huyforum.s2.make-time-for",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "have access to",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Có thể tiếp cận hoặc sử dụng một thứ",
            cefrLevel: nil,
            exampleSentence: "Students have access to the computer room after class.",
            exampleTranslation: "Học sinh có thể sử dụng phòng máy sau giờ học.",
            inSentenceExplanation: "Trong câu này, have access to diễn tả học sinh có quyền và khả năng sử dụng phòng máy sau giờ học, chưa khẳng định các em đã vào sử dụng.",
            usageComparisonNote: "Have access to chỉ khẳng định quyền hoặc khả năng sử dụng địa điểm, dịch vụ hay nguồn thông tin — chưa khẳng định người đó đã dùng. Phần sau giới từ to là đối tượng được sử dụng.",
            grammarPattern: "have access to + danh từ",
            collocations: ["have access to the computer room", "have access to free classes", "have access to these records"],
            additionalExamples: [
                "I don't have access to a quiet room at home.",
                "Students have access to free language classes.",
                "Only the support team has access to these records."
            ],
            contextualPromptQuestion: "Bạn muốn nói rằng sinh viên trong trường được quyền tham gia các lớp ngôn ngữ miễn phí (chưa khẳng định tất cả đều tham gia):",
            contextualClozeSentence: "All members [ ______ ] free online workshops every weekend.",
            contextualClozeAnswer: "have access to",
            acceptedAnswers: [],
            senseIdentifier: "huyforum.s2.have-access-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "be within reach",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Nằm trong tầm với hoặc khả năng đạt được",
            cefrLevel: nil,
            exampleSentence: "With the discount, the course is finally within reach.",
            exampleTranslation: "Nhờ được giảm giá, cuối cùng tôi cũng có khả năng chi trả cho khoá học.",
            inSentenceExplanation: "Trong câu mẫu này, within reach nói về khả năng tài chính: nhờ giảm giá, khoá học đã nằm trong tầm chi trả.",
            usageComparisonNote: "Be within reach (trong tầm với / khả năng đạt được) đối lập với be out of reach (ngoài khả năng đạt được hoặc chi trả). Chia động từ be theo chủ ngữ và thì (am, is, are, was).",
            grammarPattern: "be within reach",
            collocations: ["finally within reach", "within reach of", "put a goal within reach"],
            contextualPromptQuestion: "Nhờ suất học bổng mới, chương trình học mà bạn mong muốn cuối cùng đã nằm trong khả năng chi trả:",
            contextualClozeSentence: "Thanks to the scholarship, the degree is now [ ______ ] for her.",
            contextualClozeAnswer: "within reach",
            acceptedAnswers: [],
            senseIdentifier: "huyforum.s2.be-within-reach",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "be out of reach",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Ngoài khả năng đạt được hoặc chi trả",
            cefrLevel: nil,
            exampleSentence: "Buying a home is still out of reach for us.",
            exampleTranslation: "Việc mua nhà vẫn nằm ngoài khả năng của chúng tôi.",
            inSentenceExplanation: "Trong câu này, out of reach diễn tả việc mua nhà vẫn vượt quá khả năng chi trả hiện tại của người nói.",
            usageComparisonNote: "Be out of reach đối lập với be within reach; ngoài nghĩa tài chính/khả năng đạt được, cụm còn có nghĩa ngoài tầm với về khoảng cách vật lý. Thường gặp mẫu put something out of reach.",
            grammarPattern: "be out of reach",
            collocations: ["still out of reach", "put this option out of reach", "out of reach for"],
            additionalExamples: [
                "However, higher rents may put this option out of reach for some employees."
            ],
            contextualPromptQuestion: "Giá thuê tăng mạnh khiến việc sống gần trung tâm vượt quá khả năng chi trả của nhiều nhân viên:",
            contextualClozeSentence: "Because rents rose sharply, a city-centre flat remains [ ______ ] for many graduates.",
            contextualClozeAnswer: "out of reach",
            acceptedAnswers: [],
            senseIdentifier: "huyforum.s2.be-out-of-reach",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Tích hợp bài "2. Thời gian và khả năng đáp ứng" từ `Huy_Forum_Vocabulary.pdf` vào Collection Giao tiếp có sẵn (`Communication` hoặc `Language & Communication`), không tạo bộ mặc định mới trên Trang chủ.
    @discardableResult
    static func ensureHuyForumTimeAndAvailabilityLessonIntegrated(
        context: ModelContext,
        now: Date = Date()
    ) -> ContextualLessonIntegrationReport {
        ContextualLessonIntegrator.integrate(
            entries: huyForumTimeAndAvailabilityEntries,
            preferredCollectionNames: ["Communication", "Language & Communication"],
            context: context,
            now: now
        )
    }

    // MARK: - V31.0 Complete 10-Topic PDF Integration (`Huy_Forum_Vocabulary.pdf`, pp. 2–16) & Verified UK/US IPA Catalog

    struct VerifiedIPAEntry: Sendable, Equatable {
        public let uk: String
        public let us: String
        public let source: String
    }

    /// Kho IPA UK/US đã đối chiếu theo từ + từ loại chuẩn từ từ điển học thuật; tuyệt đối không suy ra từ mặt chữ.
    static var verifiedIPACatalog: [String: VerifiedIPAEntry] {
        VerifiedIPALexicon.curatedPOSCatalog
    }

    static func verifiedIPA(for term: String, partOfSpeech: String) -> VerifiedIPAEntry? {
        VerifiedIPALexicon.lookup(word: term, partOfSpeech: partOfSpeech)
    }

    /// Bổ sung dần IPA UK/US và nguồn đối chiếu cho các từ đã xác minh trong cơ sở dữ liệu (từ `curatedPOSCatalog` và `NSDataAsset` `"VerifiedIPALexicon"`).
    /// Bảo vệ bản ghi người dùng tự sửa; không chạm vào ID, CEFR hay tiến độ học; các mục chưa có giữ nguyên để hiển thị `"Chưa có phiên âm"`.
    @discardableResult
    static func enrichVerifiedIPAIfMissing(context: ModelContext) -> Int {
        let allWords = (try? context.fetch(FetchDescriptor<VocabularyWord>())) ?? []
        var updatedCount = 0

        for word in allWords {
            if word.isUserCustomized == true,
               (!word.ipa.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !(word.ipaUK ?? "").isEmpty
                || !(word.ipaUS ?? "").isEmpty) {
                continue
            }
            guard let verified = verifiedIPA(for: word.word, partOfSpeech: word.partOfSpeech) else {
                continue
            }
            var mutated = false
            let curatedStrict = VerifiedIPALexicon.curatedLookupStrict(word: word.word, partOfSpeech: word.partOfSpeech)
            let isStaleWiktionary = (word.ipaSource ?? "").contains("Wiktionary IPA-Dict")

            // Nâng cấp chính xác IPA theo từ loại cho heteronym / 29 từ ghép khi có bản curated theo POS và chưa bị user tự sửa
            if let curated = curatedStrict, isStaleWiktionary, word.isUserCustomized != true {
                if !curated.uk.isEmpty && word.ipaUK != curated.uk {
                    word.ipaUK = curated.uk
                    mutated = true
                }
                if !curated.us.isEmpty && word.ipaUS != curated.us {
                    word.ipaUS = curated.us
                    mutated = true
                }
                if word.ipaSource != curated.source {
                    word.ipaSource = curated.source
                    mutated = true
                }
                let primary = !curated.us.isEmpty ? curated.us : curated.uk
                if !primary.isEmpty && word.ipa != primary {
                    word.ipa = primary
                    mutated = true
                }
            }

            if (word.ipaUK ?? "").isEmpty && !verified.uk.isEmpty {
                word.ipaUK = verified.uk
                mutated = true
            }
            if (word.ipaUS ?? "").isEmpty && !verified.us.isEmpty {
                word.ipaUS = verified.us
                mutated = true
            }
            if (word.ipaSource ?? "").isEmpty {
                word.ipaSource = verified.source
                mutated = true
            }
            if word.ipa.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let fallback = !verified.us.isEmpty ? verified.us : verified.uk
                if !fallback.isEmpty {
                    word.ipa = fallback
                    mutated = true
                }
            }
            if mutated {
                updatedCount += 1
            }
        }

        if updatedCount > 0 {
            try? context.save()
        }
        return updatedCount
    }

    /// Nhóm 1 (trang 2–3): Mong muốn, sở thích và lựa chọn
    static let huyForumSection1Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "want to",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Muốn làm gì",
            cefrLevel: nil,
            exampleSentence: "I want to learn how to cook.",
            exampleTranslation: "Tôi muốn học nấu ăn.",
            inSentenceExplanation: "Trong câu này, want to + V diễn tả mong muốn trực tiếp học một kỹ năng.",
            usageComparisonNote: "Want to diễn tả mong muốn; prefer diễn tả sở thích khi so sánh hai lựa chọn; tend to nói về thói quen thường xảy ra.",
            grammarPattern: "want to + V",
            collocations: ["want to learn", "want to travel", "want to improve"],
            contextualPromptQuestion: "Bạn muốn nói trực tiếp về mong muốn đăng ký một lớp nấu ăn vào tháng tới:",
            contextualClozeSentence: "Next month, we [ ______ ] join an evening cooking class.",
            contextualClozeAnswer: "want to",
            senseIdentifier: "huyforum.s1.want-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "prefer A to B",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Thích A hơn B",
            cefrLevel: nil,
            exampleSentence: "I prefer studying alone to studying in a group.",
            exampleTranslation: "Tôi thích học một mình hơn học nhóm.",
            inSentenceExplanation: "Trong câu này, hai cụm V-ing (studying alone và studying in a group) được nối bằng giới từ to.",
            usageComparisonNote: "Trong cấu trúc prefer A to B, A và B phải cùng dạng (hai danh từ hoặc hai cụm V-ing) và nối bằng to, như prefer tea to coffee. Không dùng than.",
            grammarPattern: "prefer A to B (danh từ hoặc V-ing tương ứng)",
            collocations: ["prefer tea to coffee", "prefer studying alone", "prefer quiet places"],
            contextualPromptQuestion: "Khi so sánh hai thói quen buổi sáng và bạn thích uống trà hơn cà phê:",
            contextualClozeSentence: "In the morning, I [ ______ ] tea to coffee because it feels calmer.",
            contextualClozeAnswer: "prefer",
            acceptedAnswers: ["prefer", "prefer A to B"],
            senseIdentifier: "huyforum.s1.prefer-a-to-b",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "tend to",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Có xu hướng làm gì; việc đó thường xảy ra nhưng không phải luôn luôn",
            cefrLevel: nil,
            exampleSentence: "I tend to study late at night.",
            exampleTranslation: "Tôi thường có xu hướng học vào đêm muộn.",
            inSentenceExplanation: "Trong câu này, tend to + V nêu thói quen hay xu hướng lặp lại vào buổi tối, không mang tính tuyệt đối 100%.",
            usageComparisonNote: "Tend to nói về thói quen hay điều thường xảy ra; khác với be inclined to (nghiêng về một ý kiến hoặc hướng quyết định).",
            grammarPattern: "tend to + V",
            collocations: ["tend to study late", "tend to agree", "tend to forget"],
            contextualPromptQuestion: "Bạn muốn mô tả thói quen phổ biến của sinh viên vào mùa đông (không khẳng định lúc nào cũng vậy):",
            contextualClozeSentence: "During rainy evenings, people [ ______ ] stay indoors and read.",
            contextualClozeAnswer: "tend to",
            senseIdentifier: "huyforum.s1.tend-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "opt for",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Chọn một phương án trong các lựa chọn",
            cefrLevel: nil,
            exampleSentence: "We opted for a smaller flat to keep the rent down.",
            exampleTranslation: "Chúng tôi chọn căn hộ nhỏ hơn để giảm tiền thuê.",
            inSentenceExplanation: "Trong câu này, opted for cho biết người nói đã cân nhắc các mức giá và quyết định chọn căn hộ nhỏ.",
            usageComparisonNote: "Opt for + danh từ nhấn mạnh việc chốt chọn một phương án cụ thể giữa nhiều lựa chọn.",
            grammarPattern: "opt for + danh từ",
            collocations: ["opt for a smaller flat", "opt for the weekend class", "opt for quality"],
            additionalExamples: [
                "I opted for a flat near the office.",
                "Actually, the late finish would make it difficult to get home, so I opted for the weekend class instead."
            ],
            contextualPromptQuestion: "Sau khi cân nhắc thời gian và chi phí, bạn chọn gói thuê bao năm thay vì theo tháng:",
            contextualClozeSentence: "To reduce monthly fees, many families [ ______ ] the annual plan.",
            contextualClozeAnswer: "opt for",
            acceptedAnswers: ["opted for"],
            senseIdentifier: "huyforum.s1.opt-for",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "prioritise",
            partOfSpeech: "Động từ",
            vietnameseMeaning: "Đặt việc gì ở vị trí ưu tiên",
            cefrLevel: nil,
            exampleSentence: "I prioritise getting enough sleep during exam week.",
            exampleTranslation: "Trong tuần thi, tôi ưu tiên ngủ đủ.",
            inSentenceExplanation: "Trong câu này, prioritise đi với V-ing (getting enough sleep) để nêu việc được đặt lên hàng đầu.",
            usageComparisonNote: "Prioritise + danh từ/V-ing nhấn mạnh thứ tự ưu tiên; có thể viết dạng Anh-Mỹ là prioritize.",
            grammarPattern: "prioritise + danh từ / V-ing",
            collocations: ["prioritise getting enough sleep", "prioritise key tasks", "prioritise health"],
            contextualPromptQuestion: "Khi lịch tuần có nhiều việc nhưng bạn đặt việc rà soát từ mới lên hàng đầu mỗi sáng:",
            contextualClozeSentence: "Busy learners should [ ______ ] reviewing difficult words before starting new ones.",
            contextualClozeAnswer: "prioritise",
            acceptedAnswers: ["prioritize"],
            senseIdentifier: "huyforum.s1.prioritise",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "be inclined to",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Nghiêng về một cách nghĩ hoặc hành động",
            cefrLevel: nil,
            exampleSentence: "I'm inclined to agree with her, but I need more information.",
            exampleTranslation: "Tôi nghiêng về việc đồng ý với cô ấy nhưng vẫn cần thêm thông tin.",
            inSentenceExplanation: "Trong câu này, I'm inclined to agree diễn tả người nói hơi thiên về ý kiến đó nhưng chưa chốt hoàn toàn.",
            usageComparisonNote: "Be inclined to cho biết xu hướng đồng tình hoặc lựa chọn tạm thời dựa trên thông tin hiện có, khác với tend to nói về thói quen.",
            grammarPattern: "be inclined to + V",
            collocations: ["be inclined to agree", "be inclined to think", "be inclined to accept"],
            contextualPromptQuestion: "Sau khi xem bản nháp, bạn thiên về phương án chọn thiết kế tối giản hơn dù vẫn muốn nghe góp ý:",
            contextualClozeSentence: "After checking the test results, we [ ______ ] keep the simpler schedule.",
            contextualClozeAnswer: "are inclined to",
            acceptedAnswers: ["be inclined to", "inclined to"],
            senseIdentifier: "huyforum.s1.be-inclined-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Nhóm 3 (trang 5–6): Khó khăn và cách giải quyết
    static let huyForumSection3Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "find it difficult to",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Thấy khó làm gì",
            cefrLevel: nil,
            exampleSentence: "I find it difficult to concentrate in a noisy room.",
            exampleTranslation: "Tôi thấy khó tập trung trong phòng ồn.",
            inSentenceExplanation: "Trong câu này, chủ ngữ giả it thay cho cụm động từ to concentrate phía sau.",
            usageComparisonNote: "Luôn dùng cấu trúc find it difficult to + V (cần có it trước difficult).",
            grammarPattern: "find it difficult to + V",
            collocations: ["find it difficult to concentrate", "find it difficult to explain", "find it difficult to follow"],
            contextualPromptQuestion: "Bạn muốn nói rằng bản thân thấy khó tập trung khi xung quanh có quá nhiều tiếng ồn:",
            contextualClozeSentence: "Many readers [ ______ ] stay focused when notifications keep ringing.",
            contextualClozeAnswer: "find it difficult to",
            senseIdentifier: "huyforum.s3.find-it-difficult-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "ask for help",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Nhờ hoặc xin sự giúp đỡ",
            cefrLevel: nil,
            exampleSentence: "I asked a colleague for help with the report.",
            exampleTranslation: "Tôi nhờ một đồng nghiệp giúp làm báo cáo.",
            inSentenceExplanation: "Trong câu này, mẫu mở rộng là ask someone for help (nhờ ai đó giúp đỡ một việc).",
            usageComparisonNote: "Khi nêu cụ thể người được nhờ, đặt tân ngữ ở giữa: ask someone for help (không dùng ask help someone).",
            grammarPattern: "ask for help / ask someone for help",
            collocations: ["ask a colleague for help", "ask for help with", "be afraid to ask for help"],
            contextualPromptQuestion: "Khi gặp bài khó, bạn chủ động xin sự hỗ trợ từ bạn học hoặc giáo viên:",
            contextualClozeSentence: "Whenever a grammar rule feels unclear, it helps to [ ______ ] early.",
            contextualClozeAnswer: "ask for help",
            senseIdentifier: "huyforum.s3.ask-for-help",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "struggle with",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Gặp nhiều khó khăn và phải cố gắng",
            cefrLevel: nil,
            exampleSentence: "I still struggle to follow conversations when several people speak at once.",
            exampleTranslation: "Tôi vẫn khó theo kịp cuộc trò chuyện khi nhiều người nói cùng lúc.",
            inSentenceExplanation: "Trong câu mẫu dùng struggle to + V; khi theo sau là danh từ hoặc chủ đề cụ thể thì dùng struggle with + danh từ.",
            usageComparisonNote: "Struggle with + danh từ và struggle to + V đều diễn tả gặp khó khăn và phải xoay xở cố gắng.",
            grammarPattern: "struggle with + danh từ / struggle to + V",
            collocations: ["struggle with prepositions", "struggle with time management", "struggle to follow"],
            contextualPromptQuestion: "Bạn muốn nói nhiều người học vẫn gặp khó khăn với phần chia giới từ trong tiếng Anh:",
            contextualClozeSentence: "Even intermediate students sometimes [ ______ ] English prepositions in context.",
            contextualClozeAnswer: "struggle with",
            acceptedAnswers: ["struggle to"],
            senseIdentifier: "huyforum.s3.struggle-with",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "deal with",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Xử lý hoặc ứng phó với điều gì",
            cefrLevel: nil,
            exampleSentence: "I'm dealing with a problem with my booking.",
            exampleTranslation: "Tôi đang xử lý một trục trặc với đơn đặt chỗ.",
            inSentenceExplanation: "Trong câu này, be dealing with cho biết việc xử lý sự cố đặt chỗ đang diễn ra ở hiện tại.",
            usageComparisonNote: "Deal with the issue bắt buộc có giới từ with; trái lại address the issue không dùng with.",
            grammarPattern: "deal with + danh từ",
            collocations: ["deal with a problem", "deal with complaints", "deal with pressure"],
            contextualPromptQuestion: "Khi gặp lỗi đặt hàng và cần nói bộ phận hỗ trợ đang trực tiếp xử lý vấn đề này:",
            contextualClozeSentence: "The support desk knows how to [ ______ ] urgent delivery issues.",
            contextualClozeAnswer: "deal with",
            senseIdentifier: "huyforum.s3.deal-with",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "address a problem",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Chú ý đến và tìm cách xử lý một vấn đề",
            cefrLevel: nil,
            exampleSentence: "The new schedule is intended to address the problem of long waiting times.",
            exampleTranslation: "Lịch mới nhằm xử lý vấn đề thời gian chờ quá lâu.",
            inSentenceExplanation: "Trong câu này, address a problem cho biết vấn đề đang được chú ý xử lý, chưa khẳng định đã giải quyết xong hoàn toàn.",
            usageComparisonNote: "Vấn đề đi ngay sau động từ address (address the issue); cấu trúc address with the issue là sai. Còn deal with the issue cần giới từ with.",
            grammarPattern: "address + a problem / an issue",
            collocations: ["address the problem", "address the issue", "address concerns"],
            contextualPromptQuestion: "Khi muốn nói giải pháp mới nhắm vào việc xử lý trực tiếp vấn đề chờ đợi kéo dài (không dùng with):",
            contextualClozeSentence: "Extra bus lanes were opened to [ ______ ] of morning congestion.",
            contextualClozeAnswer: "address the problem",
            acceptedAnswers: ["address a problem", "address the issue"],
            senseIdentifier: "huyforum.s3.address-a-problem",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "overcome an obstacle",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Vượt qua được một trở ngại hoặc khó khăn",
            cefrLevel: nil,
            exampleSentence: "With regular practice, she overcame her fear of speaking in public.",
            exampleTranslation: "Nhờ luyện tập đều đặn, cô ấy đã vượt qua nỗi sợ nói trước đám đông.",
            inSentenceExplanation: "Trong câu mẫu, dạng quá khứ overcame khẳng định cô ấy đã vượt qua được nỗi sợ chứ không chỉ đang cố gắng.",
            usageComparisonNote: "Address a problem là đang xử lý; overcome khẳng định đã vượt qua được khó khăn. Dùng try to overcome nếu mới chỉ nói nỗ lực.",
            grammarPattern: "overcome + an obstacle / a difficulty",
            collocations: ["overcome fear", "overcome an obstacle", "overcome a difficulty"],
            contextualPromptQuestion: "Nhờ kiên trì luyện mỗi ngày, người học có thể vượt qua trở ngại ngại nói tiếng Anh:",
            contextualClozeSentence: "With daily audio practice, learners can [ ______ ] in listening.",
            contextualClozeAnswer: "overcome an obstacle",
            acceptedAnswers: ["overcome a difficulty", "overcome obstacles"],
            senseIdentifier: "huyforum.s3.overcome-an-obstacle",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Nhóm 4 (trang 6–7, 14–15): Nguyên nhân và kết quả
    static let huyForumSection4Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "because of",
            partOfSpeech: "Cụm giới từ",
            vietnameseMeaning: "Vì điều gì; nêu nguyên nhân",
            cefrLevel: nil,
            exampleSentence: "The match was cancelled because of heavy rain.",
            exampleTranslation: "Trận đấu bị huỷ vì mưa lớn.",
            inSentenceExplanation: "Trong câu này, heavy rain là cụm danh từ nên đứng ngay sau giới từ ghép because of.",
            usageComparisonNote: "Sau because có thể là một mệnh đề có chủ ngữ và động từ (because it rained). Sau because of là danh từ hoặc V-ing (because of the rain), không dùng because of it rained.",
            grammarPattern: "because of + danh từ / V-ing",
            collocations: ["because of heavy rain", "because of delays", "because of the weather"],
            contextualPromptQuestion: "Trước cụm danh từ 'mưa lớn' (không có động từ chia thì), chọn cụm nêu nguyên nhân đúng ngữ pháp:",
            contextualClozeSentence: "The outdoor workshop moved indoors [ ______ ] sudden heavy rain.",
            contextualClozeAnswer: "because of",
            senseIdentifier: "huyforum.s4.because-of",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "make it easier",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Làm cho ai hoặc cái gì ở một trạng thái dễ dàng hơn",
            cefrLevel: nil,
            exampleSentence: "The clear instructions made the task easier.",
            exampleTranslation: "Hướng dẫn rõ ràng giúp nhiệm vụ trở nên dễ hơn.",
            inSentenceExplanation: "Trong câu mẫu dùng cấu trúc make + danh từ (the task) + tính từ (easier).",
            usageComparisonNote: "Mẫu chung là make + người/vật + tính từ (hoặc make it easier to + V như trong đoạn mẫu bài 11).",
            grammarPattern: "make + người/vật + tính từ",
            collocations: ["make it easier to", "make the task easier", "make life simpler"],
            additionalExamples: [
                "Living closer to work can make it easier to cook at home and rest after work."
            ],
            contextualPromptQuestion: "Bạn muốn nói ghi chú rõ ràng giúp việc ôn lại từ vựng trở nên dễ dàng hơn:",
            contextualClozeSentence: "Clear usage notes [ ______ ] to recall confusing phrases quickly.",
            contextualClozeAnswer: "make it easier",
            acceptedAnswers: ["make the task easier"],
            senseIdentifier: "huyforum.s4.make-it-easier",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "lead to",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Dẫn đến một kết quả",
            cefrLevel: nil,
            exampleSentence: "A missed delivery can lead to delays in production.",
            exampleTranslation: "Một đợt giao hàng bị lỡ có thể dẫn đến chậm trễ trong sản xuất.",
            inSentenceExplanation: "Trong câu này, lead to nối nguyên nhân đứng trước (a missed delivery) với kết quả đứng sau (delays).",
            usageComparisonNote: "Lead to và result in nêu quan hệ nguyên nhân -> kết quả; khác với result from đi theo chiều ngược lại (kết quả <- nguyên nhân).",
            grammarPattern: "lead to + danh từ / V-ing",
            collocations: ["lead to delays", "lead to better results", "lead to confusion"],
            contextualPromptQuestion: "Khi một sai sót nhỏ ở bước đầu có thể kéo theo kết quả chậm trễ ở khâu sau:",
            contextualClozeSentence: "Poor sleep habits often [ ______ ] lower concentration during morning classes.",
            contextualClozeAnswer: "lead to",
            senseIdentifier: "huyforum.s4.lead-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "result from",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Là kết quả của điều gì; nêu nguyên nhân phía sau kết quả",
            cefrLevel: nil,
            exampleSentence: "The delay resulted from a technical fault.",
            exampleTranslation: "Việc chậm trễ bắt nguồn từ một lỗi kỹ thuật.",
            inSentenceExplanation: "Trong câu này, kết quả (the delay) đứng trước và nguyên nhân (a technical fault) đứng sau result from.",
            usageComparisonNote: "Phân biệt result in (nguyên nhân -> kết quả: A fault resulted in a delay) và result from (kết quả <- nguyên nhân: The delay resulted from a fault). Đổi in thành from mà giữ nguyên hai vế sẽ làm ngược nghĩa.",
            grammarPattern: "result from + danh từ / V-ing",
            collocations: ["result from a fault", "result from carelessness", "result from changes"],
            additionalExamples: [
                "A technical fault resulted in a delay."
            ],
            contextualPromptQuestion: "Khi kết quả xấu đứng đầu câu và bạn muốn chỉ nguyên nhân đứng phía sau:",
            contextualClozeSentence: "Most misunderstandings in quick chats [ ______ ] leaving out key prepositions.",
            contextualClozeAnswer: "result from",
            acceptedAnswers: ["resulted from"],
            senseIdentifier: "huyforum.s4.result-from",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "contribute to",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Góp phần tạo ra một kết quả; không nhận là nguyên nhân duy nhất",
            cefrLevel: nil,
            exampleSentence: "Poor lighting can contribute to accidents.",
            exampleTranslation: "Ánh sáng kém có thể góp phần gây tai nạn.",
            inSentenceExplanation: "Trong câu này, contribute to khẳng định ánh sáng kém có vai trò tạo ra tai nạn, nhưng không phải yếu tố duy nhất.",
            usageComparisonNote: "To trong contribute to là giới từ, nên sau đó dùng danh từ hoặc V-ing (contributed to reducing costs), không dùng contribute to reduce.",
            grammarPattern: "contribute to + danh từ / V-ing",
            collocations: ["contribute to reducing costs", "contribute to accidents", "contribute to success"],
            additionalExamples: [
                "The change contributed to reducing costs."
            ],
            contextualPromptQuestion: "Bạn muốn nêu một yếu tố góp phần tạo ra cải thiện mà không khẳng định đó là nguyên nhân duy nhất:",
            contextualClozeSentence: "Listening to short stories daily can [ ______ ] stronger vocabulary recall.",
            contextualClozeAnswer: "contribute to",
            senseIdentifier: "huyforum.s4.contribute-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "be associated with",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Có mối liên hệ với điều gì; bản thân cụm này không xác lập quan hệ nhân quả",
            cefrLevel: nil,
            exampleSentence: "In this example, longer working hours are associated with lower job satisfaction.",
            exampleTranslation: "Trong ví dụ này, thời gian làm việc dài hơn có liên hệ với mức độ hài lòng về công việc thấp hơn.",
            inSentenceExplanation: "Trong câu này, hai hiện tượng đi cùng nhau trong số liệu nên dùng be associated with để tránh kết luận nhân quả vội vàng.",
            usageComparisonNote: "Contribute to vẫn khẳng định một yếu tố có vai trò tạo ra kết quả. Khi thông tin chỉ cho thấy hai hiện tượng đi cùng nhau, dùng be associated with hoặc show an association between X and Y.",
            grammarPattern: "be associated with + danh từ",
            collocations: ["be associated with stress", "show an association", "closely associated with"],
            additionalExamples: [
                "The results show an association between X and Y."
            ],
            contextualPromptQuestion: "Khi số liệu chỉ cho thấy hai xu hướng đi cùng nhau và chưa chứng minh được bên nào gây ra bên nào:",
            contextualClozeSentence: "In the report, regular review sessions [ ______ ] steadier memory scores.",
            contextualClozeAnswer: "are associated with",
            acceptedAnswers: ["be associated with", "associated with"],
            senseIdentifier: "huyforum.s4.be-associated-with",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Nhóm 5 (trang 7–8, 16): Sự thay đổi
    static let huyForumSection5Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "get better",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Tốt lên, khá hơn hoặc hồi phục, tuỳ đối tượng",
            cefrLevel: nil,
            exampleSentence: "My listening is getting better, but I still miss some details.",
            exampleTranslation: "Kỹ năng nghe của tôi đang khá hơn nhưng tôi vẫn bỏ sót vài chi tiết.",
            inSentenceExplanation: "Trong câu này, is getting better mô tả kỹ năng nghe đang tiến triển tích cực dần lên.",
            usageComparisonNote: "Get better dùng cho kỹ năng, tình trạng sức khoẻ hoặc chất lượng dần cải thiện; đối lập với get worse.",
            grammarPattern: "get better",
            collocations: ["getting better at", "slowly get better", "feel much better"],
            contextualPromptQuestion: "Sau một thời gian luyện nghe, bạn muốn nói kỹ năng của mình đang tiến bộ hơn:",
            contextualClozeSentence: "If you review aloud each day, your fluency will soon [ ______ ].",
            contextualClozeAnswer: "get better",
            senseIdentifier: "huyforum.s5.get-better",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "get worse",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Tệ đi hoặc trở nên nghiêm trọng hơn",
            cefrLevel: nil,
            exampleSentence: "The traffic gets worse after five.",
            exampleTranslation: "Tình trạng giao thông trở nên tệ hơn sau năm giờ.",
            inSentenceExplanation: "Trong câu này, gets worse mô tả mức độ kẹt xe tăng nặng vào khung giờ tan tầm.",
            usageComparisonNote: "Get worse nói về chất lượng hoặc tình trạng xấu đi; đối lập trực tiếp với get better.",
            grammarPattern: "get worse",
            collocations: ["traffic gets worse", "symptoms get worse", "gradually get worse"],
            contextualPromptQuestion: "Bạn muốn cảnh báo một vấn đề sẽ nghiêm trọng hơn nếu không xử lý sớm:",
            contextualClozeSentence: "Without regular review, small memory gaps tend to [ ______ ] after two weeks.",
            contextualClozeAnswer: "get worse",
            senseIdentifier: "huyforum.s5.get-worse",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "increase from A to B",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Tăng từ mức A lên mức B",
            cefrLevel: nil,
            exampleSentence: "The monthly fee increased from £20 to £25.",
            exampleTranslation: "Phí hằng tháng tăng từ 20 lên 25 bảng.",
            inSentenceExplanation: "Trong câu này, from £20 là mức ban đầu và to £25 là mức cuối cùng sau khi tăng.",
            usageComparisonNote: "Phí tăng from £20 to £25 là tăng by £5, không phải by £25. To chỉ mức cuối (increased to £25); by chỉ độ thay đổi.",
            grammarPattern: "increase from A to B",
            collocations: ["increase from ... to", "increase to £25", "increase by £5"],
            additionalExamples: [
                "The price increased to £25."
            ],
            contextualPromptQuestion: "Khi muốn nêu rõ mức giá ban đầu (20 bảng) và mức cuối (25 bảng) sau khi tăng:",
            contextualClozeSentence: "Last year, the club membership fee [ ______ ] £20 to £25.",
            contextualClozeAnswer: "increased from",
            acceptedAnswers: ["increase from", "increase from A to B"],
            senseIdentifier: "huyforum.s5.increase-from-a-to-b",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "fall from A to B",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Giảm từ mức A xuống mức B",
            cefrLevel: nil,
            exampleSentence: "The number of complaints fell from 40 to 25.",
            exampleTranslation: "Số khiếu nại giảm từ 40 xuống 25.",
            inSentenceExplanation: "Trong câu này, fell from 40 to 25 chỉ rõ số khiếu nại xuất phát ở 40 và hạ xuống còn 25.",
            usageComparisonNote: "Tương tự increase from A to B, dùng from ... to cho điểm đầu–cuối và dùng by để chỉ phần chênh lệch giảm đi (15).",
            grammarPattern: "fall from A to B",
            collocations: ["fell from 40 to 25", "fall sharply", "fall steadily"],
            contextualPromptQuestion: "Bạn muốn báo cáo số ca lỗi giảm từ 60 xuống còn 35 tuần này:",
            contextualClozeSentence: "After the update, weekly bug reports [ ______ ] 60 to 35.",
            contextualClozeAnswer: "fell from",
            acceptedAnswers: ["fall from", "fall from A to B"],
            senseIdentifier: "huyforum.s5.fall-from-a-to-b",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "level off",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Ngừng tăng hoặc giảm rõ rệt và ổn định quanh một mức",
            cefrLevel: nil,
            exampleSentence: "After rising for three months, sales levelled off.",
            exampleTranslation: "Sau khi tăng trong ba tháng, doanh số chững lại và ổn định.",
            inSentenceExplanation: "Trong câu này, levelled off cho biết đà tăng doanh số đã chững lại và đi ngang quanh một ngưỡng ổn định.",
            usageComparisonNote: "Level off không có nghĩa giữ nguyên tuyệt đối từng con số; nó mô tả xu hướng tăng hoặc giảm chuyển sang tương đối ổn định.",
            grammarPattern: "level off",
            collocations: ["sales levelled off", "gradually level off", "begin to level off"],
            contextualPromptQuestion: "Sau giai đoạn tăng mạnh đầu quý, đường biểu đồ bắt đầu đi ngang ổn định:",
            contextualClozeSentence: "Following a sharp rise in March, daily downloads began to [ ______ ] in April.",
            contextualClozeAnswer: "level off",
            senseIdentifier: "huyforum.s5.level-off",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "give way to",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Nhường chỗ cho, được thay thế bởi",
            cefrLevel: nil,
            exampleSentence: "Printed notices have gradually given way to messages in the residents' chat group.",
            exampleTranslation: "Thông báo in đã dần nhường chỗ cho tin nhắn trong nhóm chat của cư dân.",
            inSentenceExplanation: "Trong câu này, thông báo in là cách cũ và tin nhắn nhóm chat là cách dần thay thế nó.",
            usageComparisonNote: "Give way to diễn tả sự thay thế (cái cũ nhường chỗ cho cái mới), khác với sự sụt giảm số lượng đơn thuần.",
            grammarPattern: "give way to + danh từ",
            collocations: ["give way to digital messages", "gradually give way to"],
            contextualPromptQuestion: "Khi một thói quen cũ không biến mất suông mà dần được thay thế bằng hình thức mới tiện hơn:",
            contextualClozeSentence: "Paper bus tickets have slowly [ ______ ] mobile passes across the city.",
            contextualClozeAnswer: "given way to",
            acceptedAnswers: ["give way to"],
            senseIdentifier: "huyforum.s5.give-way-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Nhóm 6 (trang 8–9): So sánh và cân nhắc lựa chọn
    static let huyForumSection6Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "the same as",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Giống hoặc bằng một đối tượng ở điểm đang xét",
            cefrLevel: nil,
            exampleSentence: "My answer is the same as yours.",
            exampleTranslation: "Câu trả lời của tôi giống của bạn.",
            inSentenceExplanation: "Trong câu này, the same as so sánh trực tiếp câu trả lời của người nói với của người nghe.",
            usageComparisonNote: "Luôn đi kèm mạo từ the và giới từ as: the same as + danh từ (tránh dùng the same with).",
            grammarPattern: "the same as + danh từ",
            collocations: ["the same as yours", "the same price as", "remain the same as"],
            contextualPromptQuestion: "Khi muốn khẳng định quy tắc tính điểm hôm nay hoàn toàn giống buổi trước:",
            contextualClozeSentence: "The passing rule for this quiz is [ ______ ] yesterday's challenge.",
            contextualClozeAnswer: "the same as",
            senseIdentifier: "huyforum.s6.the-same-as",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "different from",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Khác với điều gì",
            cefrLevel: nil,
            exampleSentence: "The job is different from what I expected.",
            exampleTranslation: "Công việc khác với những gì tôi hình dung.",
            inSentenceExplanation: "Trong câu này, what I expected đóng vai trò cụm danh từ đứng sau giới từ from.",
            usageComparisonNote: "Cách dùng chuẩn phổ biến trong bài viết học thuật là different from.",
            grammarPattern: "different from + danh từ",
            collocations: ["different from expectations", "completely different from", "slightly different from"],
            contextualPromptQuestion: "Bạn muốn nói ngữ cảnh sử dụng thực tế khác hẳn so với ví dụ sách giáo khoa cũ:",
            contextualClozeSentence: "Natural workplace phrases are often [ ______ ] formal essay templates.",
            contextualClozeAnswer: "different from",
            senseIdentifier: "huyforum.s6.different-from",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "compared with",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "So với một đối tượng làm mốc",
            cefrLevel: nil,
            exampleSentence: "Compared with the old model, this phone has a longer battery life.",
            exampleTranslation: "So với mẫu cũ, điện thoại này có thời lượng pin dài hơn.",
            inSentenceExplanation: "Trong câu này, 'the old model' được so sánh tương ứng trực tiếp với 'this phone'.",
            usageComparisonNote: "Khi so sánh, cần giữ hai đối tượng tương ứng: Compared with the old model, this phone... Tránh viết Compared with the old model, the battery life... vì dễ hiểu nhầm so pin với cả chiếc điện thoại.",
            grammarPattern: "compared with + danh từ",
            collocations: ["compared with last year", "compared with the old model"],
            contextualPromptQuestion: "Bạn muốn mở đầu câu để so sánh ứng dụng bản mới với phiên bản năm ngoái:",
            contextualClozeSentence: "[ ______ ] last season's model, the new camera loads twice as fast.",
            contextualClozeAnswer: "Compared with",
            acceptedAnswers: ["compared with"],
            senseIdentifier: "huyforum.s6.compared-with",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "unlike",
            partOfSpeech: "Giới từ",
            vietnameseMeaning: "Khác với; làm rõ một điểm đối lập",
            cefrLevel: nil,
            exampleSentence: "Unlike her brother, Mai enjoys cooking.",
            exampleTranslation: "Khác với anh trai, Mai thích nấu ăn.",
            inSentenceExplanation: "Trong câu này, Unlike đặt trước her brother để làm nổi bật điểm trái ngược với Mai.",
            usageComparisonNote: "Unlike đứng ngay trước danh từ/đại từ được đối chiếu, thường đặt đầu câu để tạo tương phản rõ.",
            grammarPattern: "unlike + danh từ / đại từ",
            collocations: ["unlike her brother", "unlike previous methods"],
            contextualPromptQuestion: "Khi muốn đối lập cách học chủ động hôm nay với cách học vẹt trước đây:",
            contextualClozeSentence: "[ ______ ] passive memorisation, cloze tests force active retrieval.",
            contextualClozeAnswer: "Unlike",
            acceptedAnswers: ["unlike"],
            senseIdentifier: "huyforum.s6.unlike",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "outweigh",
            partOfSpeech: "Động từ",
            vietnameseMeaning: "Có sức nặng hoặc mức quan trọng lớn hơn",
            cefrLevel: nil,
            exampleSentence: "For me, the shorter commute outweighs the higher rent.",
            exampleTranslation: "Với tôi, lợi ích đi làm gần hơn đáng giá hơn khoản tiền thuê tăng thêm.",
            inSentenceExplanation: "Trong câu này, outweighs cân nhắc hai khía cạnh (thời gian đi làm ngắn hơn vs tiền thuê cao hơn) chứ không chỉ đếm số lượng.",
            usageComparisonNote: "Khi dùng outweigh, cần nêu căn cứ cho việc đánh giá một bên quan trọng hơn bên còn lại (VD: với lợi ích–chi phí ở bài mẫu trang 14).",
            grammarPattern: "outweigh + danh từ",
            collocations: ["outweigh the cost", "outweigh the benefits", "outweigh the risks"],
            additionalExamples: [
                "For me, that extra time outweighs the extra cost.",
                "Whether the time saved outweighs the extra cost depends partly on their income and working hours."
            ],
            contextualPromptQuestion: "Khi lợi ích dài hạn của một thói quen học đáng giá hơn sự bất tiện ban đầu:",
            contextualClozeSentence: "For most learners, steady retention can [ ______ ] five minutes of daily effort.",
            contextualClozeAnswer: "outweigh",
            acceptedAnswers: ["outweighs"],
            senseIdentifier: "huyforum.s6.outweigh",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "be on a par with",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Ngang hoặc tương đương về mức độ, tiêu chuẩn hay chất lượng đang xét",
            cefrLevel: nil,
            exampleSentence: "The food here is on a par with what we had at the more expensive restaurant.",
            exampleTranslation: "Đồ ăn ở đây có chất lượng ngang với những món chúng tôi đã ăn ở nhà hàng đắt hơn.",
            inSentenceExplanation: "Trong câu này, is on a par with khẳng định chất lượng đồ ăn ở mức tương đương nhà hàng đắt tiền làm chuẩn so sánh.",
            usageComparisonNote: "On a par with không tự mang nghĩa 'xuất sắc'; nó chỉ khẳng định ngang bằng với mốc đang xét.",
            grammarPattern: "be on a par with + danh từ",
            collocations: ["be on a par with", "roughly on a par with"],
            contextualPromptQuestion: "Bạn muốn nói chất lượng âm thanh của chiếc tai nghe giá vừa phải ngang ngửa mẫu cao cấp:",
            contextualClozeSentence: "The clarity of this budget headset is now [ ______ ] studio models twice its price.",
            contextualClozeAnswer: "on a par with",
            acceptedAnswers: ["be on a par with"],
            senseIdentifier: "huyforum.s6.be-on-a-par-with",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Nhóm 7 (trang 9–10, 15): Học tập và làm việc
    static let huyForumSection7Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "learn to",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Học để làm được việc gì",
            cefrLevel: nil,
            exampleSentence: "I'm learning to drive.",
            exampleTranslation: "Tôi đang học lái xe.",
            inSentenceExplanation: "Trong câu này, learn to + V nói về quá trình học tập để nắm được kỹ năng lái xe.",
            usageComparisonNote: "Learn to + V nhấn mạnh rèn luyện để làm được một kỹ năng; khác với get used to nói về sự thích nghi thói quen.",
            grammarPattern: "learn to + V",
            collocations: ["learn to drive", "learn to cook", "learn to manage time"],
            contextualPromptQuestion: "Khi muốn diễn tả việc học một kỹ năng mới qua thực hành từng ngày:",
            contextualClozeSentence: "In the first term, trainees [ ______ ] check reports independently.",
            contextualClozeAnswer: "learn to",
            senseIdentifier: "huyforum.s7.learn-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "get used to",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Dần quen với một điều hoặc một việc",
            cefrLevel: nil,
            exampleSentence: "I'm getting used to speaking English at work.",
            exampleTranslation: "Tôi đang dần quen với việc nói tiếng Anh ở chỗ làm.",
            inSentenceExplanation: "Trong câu này, 'to' là giới từ nên động từ theo sau ở dạng V-ing (speaking).",
            usageComparisonNote: "Used to + V diễn tả thói quen quá khứ không còn nữa; be/get used to + danh từ/V-ing diễn tả sự quen thuộc hoặc đang dần thích nghi (không dùng getting used to work).",
            grammarPattern: "get used to + danh từ / V-ing",
            collocations: ["get used to working", "be used to speaking", "gradually get used to"],
            additionalExamples: [
                "I used to work at night.",
                "I'm used to working at night.",
                "I'm getting used to working here."
            ],
            contextualPromptQuestion: "Sau vài tuần đổi môi trường làm việc, bạn đang dần thích nghi với nhịp độ buổi sáng:",
            contextualClozeSentence: "After moving teams, it took two weeks to [ ______ ] the new morning stand-up.",
            contextualClozeAnswer: "get used to",
            senseIdentifier: "huyforum.s7.get-used-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "keep up with",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Theo kịp tốc độ, khối lượng hoặc sự thay đổi",
            cefrLevel: nil,
            exampleSentence: "I find it hard to keep up with all the reading for this course.",
            exampleTranslation: "Tôi thấy khó theo kịp khối lượng bài đọc của khoá học này.",
            inSentenceExplanation: "Trong câu này, keep up with diễn tả nỗ lực đuổi kịp khối lượng bài đọc liên tục của khoá học.",
            usageComparisonNote: "Luôn đi đủ ba thành phần keep up with + danh từ khi muốn nói theo kịp tốc độ hoặc nội dung.",
            grammarPattern: "keep up with + danh từ",
            collocations: ["keep up with the reading", "keep up with changes", "hard to keep up with"],
            contextualPromptQuestion: "Khi bài vở tăng nhanh và bạn cần giữ nhịp ôn tập để không bị tụt lại:",
            contextualClozeSentence: "Daily ten-minute reviews make it easy to [ ______ ] your vocabulary goal.",
            contextualClozeAnswer: "keep up with",
            senseIdentifier: "huyforum.s7.keep-up-with",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "put into practice",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Đem điều đã học hoặc ý tưởng vào thực tế",
            cefrLevel: nil,
            exampleSentence: "I tried to put the teacher's advice into practice in my next essay.",
            exampleTranslation: "Tôi thử áp dụng lời khuyên của giáo viên vào bài luận tiếp theo.",
            inSentenceExplanation: "Trong câu này, put ... into practice nhấn mạnh bước vận dụng kiến thức lý thuyết vào bài viết thực tế.",
            usageComparisonNote: "Mẫu đầy đủ là put something into practice (đặt nội dung được áp dụng vào giữa put và into practice).",
            grammarPattern: "put something into practice",
            collocations: ["put advice into practice", "put ideas into practice", "put skills into practice"],
            contextualPromptQuestion: "Khi muốn áp dụng ngay những mẫu câu vừa học vào cuộc trò chuyện hoặc bài viết thật:",
            contextualClozeSentence: "Writing short messages helps learners [ ______ ] new expressions right away.",
            contextualClozeAnswer: "put into practice",
            senseIdentifier: "huyforum.s7.put-into-practice",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "develop an understanding of",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Dần hình thành sự hiểu biết về điều gì",
            cefrLevel: nil,
            exampleSentence: "The project helped me develop an understanding of how small businesses operate.",
            exampleTranslation: "Dự án giúp tôi hiểu dần cách các doanh nghiệp nhỏ hoạt động.",
            inSentenceExplanation: "Trong câu này, develop an understanding of cho thấy sự hiểu biết được tích luỹ qua trải nghiệm dự án chứ không chỉ học thuộc.",
            usageComparisonNote: "Kết hợp tự nhiên trong văn viết và học thuật: develop an understanding of + danh từ / mệnh đề.",
            grammarPattern: "develop an understanding of + danh từ",
            collocations: ["develop an understanding of", "clear understanding of"],
            contextualPromptQuestion: "Qua từng ví dụ so sánh, bạn muốn nói người học dần hiểu rõ bản chất cách dùng cụm từ:",
            contextualClozeSentence: "Comparing real sentences helps learners [ ______ ] subtle meaning differences.",
            contextualClozeAnswer: "develop an understanding of",
            senseIdentifier: "huyforum.s7.develop-an-understanding-of",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "build on",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Phát triển tiếp từ nền tảng đã có",
            cefrLevel: nil,
            exampleSentence: "This course builds on the skills you learnt in the first term.",
            exampleTranslation: "Khoá học này phát triển tiếp những kỹ năng bạn đã học ở học kỳ đầu.",
            inSentenceExplanation: "Trong câu này, builds on cho biết khoá học mới không bắt đầu từ con số 0 mà nối tiếp nền tảng kỳ trước.",
            usageComparisonNote: "Build on + danh từ luôn hàm ý có sẵn nền tảng trước đó để mở rộng lên mức cao hơn.",
            grammarPattern: "build on + danh từ",
            collocations: ["build on skills", "build on existing knowledge", "build on feedback"],
            contextualPromptQuestion: "Bài luyện sâu phát triển tiếp trên những cụm từ cơ bản mà người học đã nhớ ở cấp Familiar:",
            contextualClozeSentence: "Advanced quizzes [ ______ ] core phrases you already recall accurately.",
            contextualClozeAnswer: "build on",
            senseIdentifier: "huyforum.s7.build-on",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Nhóm 8 (trang 10–12, 16): Các mối quan hệ và trách nhiệm
    static let huyForumSection8Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "care about",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Quan tâm, coi ai hoặc điều gì là quan trọng",
            cefrLevel: nil,
            exampleSentence: "She cares about how her students feel.",
            exampleTranslation: "Cô ấy quan tâm đến cảm nhận của học sinh.",
            inSentenceExplanation: "Trong câu này, cares about nhấn mạnh thái độ coi trọng và để tâm đến cảm xúc của học sinh.",
            usageComparisonNote: "Care about someone nhấn mạnh sự quan tâm, coi trọng; còn take care of someone nhấn mạnh việc chăm sóc hoặc trông nom trực tiếp.",
            grammarPattern: "care about + danh từ",
            collocations: ["care about feelings", "care about quality", "genuinely care about"],
            contextualPromptQuestion: "Khi muốn nói một người thầy thực sự để tâm đến cảm nhận và tiến bộ của học trò:",
            contextualClozeSentence: "Good coaches truly [ ______ ] how students build confidence day by day.",
            contextualClozeAnswer: "care about",
            acceptedAnswers: ["cares about"],
            senseIdentifier: "huyforum.s8.care-about",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "get on with",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Có quan hệ hoà thuận với ai; cách dùng phổ biến trong tiếng Anh Anh",
            cefrLevel: nil,
            exampleSentence: "I get on well with my neighbours.",
            exampleTranslation: "Tôi có quan hệ tốt với hàng xóm.",
            inSentenceExplanation: "Trong câu này, get on well with + người diễn tả mối quan hệ thân thiện, ăn ý.",
            usageComparisonNote: "Get on with someone nói về quan hệ; còn get on with your work có nghĩa tiếp tục hoặc bắt tay làm việc. Thành phần sau cụm từ quyết định nghĩa.",
            grammarPattern: "get on with + người",
            collocations: ["get on well with", "get on with colleagues", "get on with neighbours"],
            contextualPromptQuestion: "Bạn muốn nói hai đồng nghiệp mới rất hoà hợp và hợp tác ăn ý với nhau:",
            contextualClozeSentence: "Despite different backgrounds, the new flatmates [ ______ ] each other smoothly.",
            contextualClozeAnswer: "get on with",
            senseIdentifier: "huyforum.s8.get-on-with",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "rely on",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Dựa vào, trông cậy vào",
            cefrLevel: nil,
            exampleSentence: "I rely on my phone to remind me of appointments.",
            exampleTranslation: "Tôi dựa vào điện thoại để được nhắc lịch hẹn.",
            inSentenceExplanation: "Trong câu này, rely on cho thấy điện thoại đóng vai trò công cụ đáng tin cậy để nhắc việc.",
            usageComparisonNote: "Rely on đi được với cả người lẫn vật/công cụ, khác với be responsible for nói về bổn phận chịu trách nhiệm.",
            grammarPattern: "rely on + người / vật",
            collocations: ["rely on reminders", "rely on teammates", "rely on reliable sources"],
            contextualPromptQuestion: "Khi nói nhiều học viên dựa vào lịch nhắc hàng ngày trên điện thoại để giữ thói quen ôn từ:",
            contextualClozeSentence: "Many busy commuters [ ______ ] brief evening reminders to keep their study streak alive.",
            contextualClozeAnswer: "rely on",
            senseIdentifier: "huyforum.s8.rely-on",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "be responsible for",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Có trách nhiệm với một việc; ở ngữ cảnh khác còn chỉ nguyên nhân gây ra điều gì",
            cefrLevel: nil,
            exampleSentence: "I'm responsible for checking the final version.",
            exampleTranslation: "Tôi chịu trách nhiệm kiểm tra bản cuối.",
            inSentenceExplanation: "Trong câu này, giới từ bắt buộc sau responsible là for + V-ing (checking).",
            usageComparisonNote: "Cấu trúc diễn tả trách nhiệm là responsible for (I'm responsible for checking the figures), không dùng responsible of checking.",
            grammarPattern: "be responsible for + danh từ / V-ing",
            collocations: ["be responsible for checking", "be responsible for safety", "hold responsibility"],
            additionalExamples: [
                "I'm responsible for checking the figures."
            ],
            contextualPromptQuestion: "Bạn muốn phân công ai là người chịu trách nhiệm kiểm tra các số liệu cuối cùng (lưu ý giới từ):",
            contextualClozeSentence: "Each editor will [ ______ ] verifying the final table before print.",
            contextualClozeAnswer: "be responsible for",
            senseIdentifier: "huyforum.s8.be-responsible-for",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "take for granted",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Mặc nhiên xem sự hiện diện, hỗ trợ của ai hoặc điều mình có là đương nhiên",
            cefrLevel: nil,
            exampleSentence: "I took my parents' support for granted until I moved away.",
            exampleTranslation: "Trước khi chuyển đi, tôi cứ mặc nhiên xem sự hỗ trợ của bố mẹ là điều luôn có.",
            inSentenceExplanation: "Trong câu này, take something for granted thể hiện sự nhìn lại khi nhận ra trước đây chưa trân trọng đúng mức.",
            usageComparisonNote: "Mẫu hoàn chỉnh là take someone/something for granted (đặt tân ngữ ở giữa take và for granted).",
            grammarPattern: "take someone/something for granted",
            collocations: ["take support for granted", "take health for granted", "never take for granted"],
            contextualPromptQuestion: "Khi muốn nói con người hay coi nhẹ những điều quen thuộc hằng ngày như sức khoẻ hay thời gian rảnh:",
            contextualClozeSentence: "We often [ ______ ] quiet weekends until our schedule becomes crowded.",
            contextualClozeAnswer: "take for granted",
            senseIdentifier: "huyforum.s8.take-for-granted",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "take into account",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Cân nhắc nhu cầu hoặc yếu tố của ai khi quyết định",
            cefrLevel: nil,
            exampleSentence: "The timetable should take working students' needs into account.",
            exampleTranslation: "Thời khoá biểu nên tính đến nhu cầu của những sinh viên đang đi làm.",
            inSentenceExplanation: "Trong câu này, working students' needs được đặt giữa take và into account như yếu tố cần xem xét khi xếp lịch.",
            usageComparisonNote: "Mẫu take something / someone's needs into account dùng khi lên kế hoạch hoặc đánh giá công bằng nhiều yếu tố.",
            grammarPattern: "take someone's needs / something into account",
            collocations: ["take needs into account", "take feedback into account", "take time into account"],
            contextualPromptQuestion: "Khi lập kế hoạch học, cần tính đến mức độ mệt mỏi sau giờ làm:",
            contextualClozeSentence: "A realistic study goal must [ ______ ] how busy your weekday evenings are.",
            contextualClozeAnswer: "take into account",
            senseIdentifier: "huyforum.s8.take-into-account",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Nhóm 9 (trang 12, 15–16): Công dụng và hiệu quả
    static let huyForumSection9Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "be useful for",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Hữu ích cho việc gì",
            cefrLevel: nil,
            exampleSentence: "This app is useful for keeping track of expenses.",
            exampleTranslation: "Ứng dụng này hữu ích cho việc theo dõi chi tiêu.",
            inSentenceExplanation: "Trong câu này, useful for + V-ing nêu công dụng cụ thể của ứng dụng.",
            usageComparisonNote: "Useful for nêu công dụng thực tế; khác với be worth + V-ing nêu sự xứng đáng với thời gian hoặc chi phí bỏ ra.",
            grammarPattern: "be useful for + danh từ / V-ing",
            collocations: ["useful for tracking", "useful for revision", "particularly useful for"],
            contextualPromptQuestion: "Bạn muốn giới thiệu công dụng thực tế của thẻ so sánh cụm từ trong app:",
            contextualClozeSentence: "Side-by-side notes can [ ______ ] avoiding common preposition errors.",
            contextualClozeAnswer: "be useful for",
            senseIdentifier: "huyforum.s9.be-useful-for",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "be worth",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Xứng đáng với chi phí, công sức hoặc thời gian bỏ ra",
            cefrLevel: nil,
            exampleSentence: "The article is worth reading if you're choosing your first camera.",
            exampleTranslation: "Bài viết đáng đọc nếu bạn đang chọn chiếc máy ảnh đầu tiên.",
            inSentenceExplanation: "Trong câu này, sau worth phải dùng V-ing (reading), không dùng to + V.",
            usageComparisonNote: "Worth reading là đáng đọc; không dùng worth to read (trang 15). Mẫu khác là It's worth spending ten minutes checking your work.",
            grammarPattern: "be worth + danh từ / V-ing",
            collocations: ["worth reading", "worth spending time", "worth the effort"],
            additionalExamples: [
                "It's worth spending ten minutes checking your work.",
                "This book is worth reading."
            ],
            contextualPromptQuestion: "Khi muốn khẳng định cuốn sách ngắn này rất đáng đọc (tránh lỗi worth to read):",
            contextualClozeSentence: "Even a five-minute morning check can [ ______ ] the effort.",
            contextualClozeAnswer: "be worth",
            senseIdentifier: "huyforum.s9.be-worth",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "benefit from",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Nhận được lợi ích từ điều gì",
            cefrLevel: nil,
            exampleSentence: "I benefited from getting feedback on each draft.",
            exampleTranslation: "Việc được góp ý cho từng bản nháp đã giúp ích cho tôi.",
            inSentenceExplanation: "Trong câu này, I là người nhận lợi ích, còn getting feedback là nguồn mang lại lợi ích đó.",
            usageComparisonNote: "Benefit from nhấn mạnh người hoặc nhóm nhận được giá trị hữu ích từ một hoạt động hay công cụ.",
            grammarPattern: "benefit from + danh từ / V-ing",
            collocations: ["benefit from feedback", "benefit from daily review", "greatly benefit from"],
            contextualPromptQuestion: "Khi nói người mới bắt đầu thu được nhiều lợi ích từ việc nghe phát âm mẫu trước khi gõ:",
            contextualClozeSentence: "First-time learners clearly [ ______ ] seeing real comparison notes right on each card.",
            contextualClozeAnswer: "benefit from",
            senseIdentifier: "huyforum.s9.benefit-from",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "meet needs",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Đáp ứng nhu cầu của ai",
            cefrLevel: nil,
            exampleSentence: "A basic laptop meets my needs because I mainly write and browse the web.",
            exampleTranslation: "Máy tính cơ bản đáp ứng nhu cầu của tôi vì tôi chủ yếu viết và duyệt web.",
            inSentenceExplanation: "Trong câu này, meets my needs chỉ mức độ chiếc máy tính cơ bản đủ phục vụ đúng nhu cầu thực tế của người nói.",
            usageComparisonNote: "Dùng dạng sở hữu cụ thể như meet my/your/students' needs để chỉ rõ nhu cầu của ai được đáp ứng.",
            grammarPattern: "meet someone's needs",
            collocations: ["meet my needs", "meet students' needs", "meet basic needs"],
            additionalExamples: [
                "At first, I thought the evening class would meet my needs."
            ],
            contextualPromptQuestion: "Khi muốn nói một lộ trình học 5 phút mỗi ngày vừa vặn đáp ứng nhu cầu ôn tập của bạn:",
            contextualClozeSentence: "A calm five-minute quiz can still [ ______ ] without feeling overwhelming.",
            contextualClozeAnswer: "meet my needs",
            acceptedAnswers: ["meet your needs", "meet needs", "meet someone's needs", "meet our needs"],
            senseIdentifier: "huyforum.s9.meet-needs",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "be effective in",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Có tác dụng đạt kết quả mong muốn",
            cefrLevel: nil,
            exampleSentence: "The reminders were effective in reducing missed appointments.",
            exampleTranslation: "Những lời nhắc có tác dụng làm giảm số cuộc hẹn bị bỏ lỡ.",
            inSentenceExplanation: "Trong câu này, effective in nhấn mạnh lời nhắc thực sự giúp giảm lỗi bỏ lỡ cuộc hẹn (đạt kết quả).",
            usageComparisonNote: "Effective nói về khả năng đạt kết quả; efficient nói về ít lãng phí thời gian, công sức hoặc chi phí. Nếu chỉ biết hệ thống giúp giảm lỗi mà chưa biết chi phí/thời gian, dùng effective in reducing errors chứ chưa đủ căn cứ kết luận efficient (trang 16).",
            grammarPattern: "be effective in + V-ing",
            collocations: ["effective in reducing errors", "prove effective in", "highly effective in"],
            contextualPromptQuestion: "Khi chỉ biết phương pháp mới giúp giảm sai sót rõ rệt (chưa có số liệu về tiết kiệm nguồn lực để gọi là efficient):",
            contextualClozeSentence: "Short spaced-repetition intervals proved [ ______ ] reducing forgotten prepositions.",
            contextualClozeAnswer: "effective in",
            acceptedAnswers: ["be effective in"],
            senseIdentifier: "huyforum.s9.be-effective-in",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "an efficient way to",
            partOfSpeech: "Cụm danh từ",
            vietnameseMeaning: "Cách làm sử dụng tốt thời gian, công sức hoặc nguồn lực, ít lãng phí",
            cefrLevel: nil,
            exampleSentence: "Batch cooking is an efficient way to prepare meals for the week.",
            exampleTranslation: "Nấu nhiều phần trong một lần là cách tiết kiệm thời gian và công sức khi chuẩn bị bữa ăn cho cả tuần.",
            inSentenceExplanation: "Trong câu này, efficient nhấn mạnh tiết kiệm đáng kể thời gian và công sức chứ không chỉ hoàn thành bữa ăn.",
            usageComparisonNote: "Một phương pháp giúp nhớ bài là effective; nếu còn hạn chế tối đa thời gian và công sức lãng phí thì mới gọi là efficient.",
            grammarPattern: "an efficient way to + V",
            collocations: ["an efficient way to study", "an efficient way to prepare", "save time efficiently"],
            contextualPromptQuestion: "Khi muốn khen một cách học vừa nhớ bài vừa tiết kiệm tối đa thời gian và công sức:",
            contextualClozeSentence: "Testing yourself before opening social apps is [ ______ ] reinforce active vocabulary.",
            contextualClozeAnswer: "an efficient way to",
            senseIdentifier: "huyforum.s9.an-efficient-way-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Nhóm 10 (trang 13, 16): Ý kiến và bằng chứng
    static let huyForumSection10Entries: [ContextualLessonEntry] = [
        ContextualLessonEntry(
            term: "I think that",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Nêu suy nghĩ hoặc ý kiến của mình",
            cefrLevel: nil,
            exampleSentence: "I think we should leave earlier.",
            exampleTranslation: "Tôi nghĩ chúng tôi nên đi sớm hơn.",
            inSentenceExplanation: "Trong giao tiếp tự nhiên có thể bỏ 'that' (I think we should...) để giới thiệu quan điểm cá nhân.",
            usageComparisonNote: "I think giới thiệu ý kiến cá nhân; phân biệt với provide evidence for khi cần dẫn bằng chứng khách quan.",
            grammarPattern: "I think (that) + mệnh đề",
            collocations: ["I think that", "I think we should", "I don't think"],
            contextualPromptQuestion: "Cách trực tiếp và tự nhiên nhất để mở đầu một nhận định cá nhân trong hội thoại:",
            contextualClozeSentence: "[ ______ ] learning collocations in real sentences beats memorising single translations.",
            contextualClozeAnswer: "I think",
            acceptedAnswers: ["I think that"],
            senseIdentifier: "huyforum.s10.i-think-that",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "not be sure whether",
            partOfSpeech: "Cụm từ",
            vietnameseMeaning: "Chưa chắc một điều có đúng hoặc có xảy ra hay không",
            cefrLevel: nil,
            exampleSentence: "I'm not sure whether the shop is open on Sundays.",
            exampleTranslation: "Tôi chưa chắc cửa hàng có mở Chủ nhật không.",
            inSentenceExplanation: "Trong câu này, whether nối hai khả năng (cửa hàng mở hoặc đóng vào Chủ nhật).",
            usageComparisonNote: "Dùng not be sure whether + mệnh đề khi chưa khẳng định được tính đúng/sai hoặc khả năng xảy ra.",
            grammarPattern: "not be sure whether + mệnh đề",
            collocations: ["not sure whether", "cannot be sure whether"],
            contextualPromptQuestion: "Khi bạn chưa chắc thư viện có còn mở cửa tối nay hay không:",
            contextualClozeSentence: "We are [ ______ ] the community library opens after eight on Fridays.",
            contextualClozeAnswer: "not sure whether",
            acceptedAnswers: ["not be sure whether"],
            senseIdentifier: "huyforum.s10.not-be-sure-whether",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "seem to",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Có vẻ như; nêu nhận định từ điều quan sát được",
            cefrLevel: nil,
            exampleSentence: "The new timetable seems to work better for evening students.",
            exampleTranslation: "Thời khoá biểu mới có vẻ phù hợp hơn với học viên buổi tối.",
            inSentenceExplanation: "Trong câu này, seems to + V giữ giọng điệu thận trọng dựa trên quan sát thực tế chứ chưa kết luận cứng nhắc.",
            usageComparisonNote: "Seem to + V phù hợp khi nêu nhận định bước đầu từ các biểu hiện quan sát được.",
            grammarPattern: "seem to + V",
            collocations: ["seem to work better", "seem to agree", "seem to improve"],
            contextualPromptQuestion: "Dựa vào phản hồi tích cực tuần này, lịch ôn mới có vẻ hợp hơn với người đi làm:",
            contextualClozeSentence: "Shorter five-word lessons [ ______ ] reduce fatigue for tired commuters.",
            contextualClozeAnswer: "seem to",
            senseIdentifier: "huyforum.s10.seem-to",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "suggest that",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Cho thấy một khả năng hoặc gợi ra nhận định suy ra từ dấu hiệu",
            cefrLevel: nil,
            exampleSentence: "The empty shelves suggest that the shop has been busy.",
            exampleTranslation: "Những kệ hàng trống cho thấy có thể cửa hàng vừa có nhiều khách.",
            inSentenceExplanation: "Trong câu này, dấu hiệu quan sát (kệ hàng trống) gợi ra nhận định rằng cửa hàng vừa bán chạy.",
            usageComparisonNote: "Suggest that trong câu mẫu nghĩa là 'gợi ra nhận định từ dấu hiệu'; còn trong I suggest that we leave earlier, suggest mang nghĩa 'đề nghị'.",
            grammarPattern: "suggest that + mệnh đề",
            collocations: ["data suggest that", "signs suggest that", "strongly suggest that"],
            contextualPromptQuestion: "Khi kết quả bài ôn cho thấy một khả năng đáng tin cậy rút ra từ dữ liệu quan sát:",
            contextualClozeSentence: "Higher recall scores after spacing [ ______ ] short daily sessions work well.",
            contextualClozeAnswer: "suggest that",
            senseIdentifier: "huyforum.s10.suggest-that",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "provide evidence for",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Cung cấp bằng chứng ủng hộ một nhận định hoặc cách giải thích",
            cefrLevel: nil,
            exampleSentence: "These results provide evidence for the idea that regular feedback helps learners revise their work more effectively.",
            exampleTranslation: "Những kết quả này cung cấp bằng chứng ủng hộ nhận định rằng góp ý thường xuyên giúp người học sửa bài hiệu quả hơn.",
            inSentenceExplanation: "Trong câu này, danh từ evidence là danh từ không đếm được, không thêm 's'.",
            usageComparisonNote: "Evidence thường là danh từ không đếm được trong cách dùng này. Kết hợp chuẩn gồm some evidence và a piece of evidence.",
            grammarPattern: "provide evidence for + danh từ",
            collocations: ["provide evidence for", "a piece of evidence", "some evidence"],
            contextualPromptQuestion: "Khi kết quả thử nghiệm là căn cứ ủng hộ một nhận định học thuật:",
            contextualClozeSentence: "Classroom trials [ ______ ] the claim that active recall beats passive re-reading.",
            contextualClozeAnswer: "provide evidence for",
            senseIdentifier: "huyforum.s10.provide-evidence-for",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        ),
        ContextualLessonEntry(
            term: "rule out",
            partOfSpeech: "Cụm động từ",
            vietnameseMeaning: "Loại trừ một khả năng hoặc phương án",
            cefrLevel: nil,
            exampleSentence: "We can't rule out a technical problem yet.",
            exampleTranslation: "Chúng tôi vẫn chưa thể loại trừ khả năng có vấn đề kỹ thuật.",
            inSentenceExplanation: "Trong câu này, can't rule out X cho biết khả năng X vẫn còn để ngỏ, chưa xác nhận đã xảy ra hay chưa.",
            usageComparisonNote: "Can't rule out X chỉ nói khả năng vẫn tồn tại, chưa nói khả năng đó cao nhất. Khi dữ liệu chỉ thấy hai yếu tố đi cùng nhau, cần diễn tả show an association thay vì vội biến thành bằng chứng nhân quả (trang 16).",
            grammarPattern: "rule out + danh từ / V-ing",
            collocations: ["can't rule out", "completely rule out", "rule out a technical fault"],
            contextualPromptQuestion: "Khi chưa đủ thông tin nên bạn vẫn chưa thể loại trừ hoàn toàn một khả năng:",
            contextualClozeSentence: "Until we check the logs, we cannot [ ______ ] a background sync delay.",
            contextualClozeAnswer: "rule out",
            senseIdentifier: "huyforum.s10.rule-out",
            sourceFile: "Huy_Forum_Vocabulary.pdf"
        )
    ]

    /// Toàn bộ 10 nhóm từ vựng từ `Huy_Forum_Vocabulary.pdf` (60 cụm từ) được ánh xạ vào các Collection sẵn có trên app.
    static var huyForumAllTopicGroups: [(section: Int, title: String, preferredCollections: [String], entries: [ContextualLessonEntry])] {
        [
            (1, "Mong muốn, sở thích và lựa chọn", ["Daily Life", "Personal Finance & Household Life"], huyForumSection1Entries),
            (2, "Thời gian và khả năng đáp ứng", ["Communication", "Language & Communication"], huyForumTimeAndAvailabilityEntries),
            (3, "Khó khăn và cách giải quyết", ["Work", "Work & Employment"], huyForumSection3Entries),
            (4, "Nguyên nhân và kết quả", ["IELTS / TOEIC", "Education & Learning"], huyForumSection4Entries),
            (5, "Sự thay đổi", ["Business", "Economy & Consumerism"], huyForumSection5Entries),
            (6, "So sánh và cân nhắc lựa chọn", ["IELTS / TOEIC", "Business"], huyForumSection6Entries),
            (7, "Học tập và làm việc", ["Education", "Education & Learning"], huyForumSection7Entries),
            (8, "Các mối quan hệ và trách nhiệm", ["Communication", "Family & Children"], huyForumSection8Entries),
            (9, "Công dụng và hiệu quả", ["Technology", "Technology & Digital Life"], huyForumSection9Entries),
            (10, "Ý kiến và bằng chứng", ["Education", "Science & Research"], huyForumSection10Entries)
        ]
    }

    /// Tích hợp trọn vẹn 10 chủ đề từ `Huy_Forum_Vocabulary.pdf` (60 cụm từ) vào các Collection sẵn có trong cơ sở dữ liệu
    /// (không tạo thêm Collection mặc định trên Trang chủ, không bịa CEFR) và bổ sung IPA UK/US đã kiểm chứng cho các mục từ có dữ liệu.
    @discardableResult
    static func ensureAllHuyForumContextualLessonsIntegrated(
        context: ModelContext,
        now: Date = Date()
    ) -> [ContextualLessonIntegrationReport] {
        var reports: [ContextualLessonIntegrationReport] = []
        for group in huyForumAllTopicGroups {
            let report = ContextualLessonIntegrator.integrate(
                entries: group.entries,
                preferredCollectionNames: group.preferredCollections,
                context: context,
                now: now
            )
            reports.append(report)
        }
        _ = enrichVerifiedIPAIfMissing(context: context)
        return reports
    }
}

// MARK: - V53.0 Giáo trình Ngữ cảnh The Forum (PDF 16 trang) — 10 Chủ đề, Mục 11 Đoạn văn & Mục 12 Sửa 8 Lỗi Thường Gặp

public struct HuyForumPDFSectionOverview: Identifiable, Sendable, Equatable {
    public let id: Int
    public let title: String
    public let subtitle: String
    public let pageRange: String
    public let keyDistinctionTitle: String
    public let keyDistinctionDetail: String
    public let senseIdentifiers: [String]
}

public struct HuyForumAccessSituationItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let contextTitle: String
    public let exampleSentence: String
    public let vietnameseAnalysis: String
}

public struct HuyForumPassageBlank: Identifiable, Sendable, Equatable {
    public let id: String
    public let correctPhrase: String
    public let distractors: [String]
    public let explanation: String

    public var options: [String] {
        [correctPhrase] + distractors
    }
}

public struct HuyForumModelPassage: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let categoryBadge: String
    public let pageLabel: String
    public let fullEnglishText: String
    public let fullVietnameseText: String
    public let discourseAnalysis: String
    /// Các đoạn xen kẽ: văn bản thường hoặc marker `{{blank_id}}`
    public let templateParts: [String]
    public let blanks: [HuyForumPassageBlank]
}

public struct HuyForumCommonMistakeItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let incorrectSentence: String
    public let contextNote: String
    public let correctedSentence: String
    public let grammarRuleSummary: String
    public let distractors: [String]
}

public enum HuyForumPDFWorkbookCatalog {
    public static let sourceDocumentTitle = "Từ vựng Tiếng Anh Theo Ngữ Cảnh"
    public static let authorAttribution = "Nguyễn Hoàng Huy · The Forum Center (16 trang)"

    public static let sections: [HuyForumPDFSectionOverview] = [
        HuyForumPDFSectionOverview(
            id: 1,
            title: "Mong muốn, sở thích và lựa chọn",
            subtitle: "Muốn, thích hơn và thường làm khác nhau thế nào?",
            pageRange: "Trang 2–3",
            keyDistinctionTitle: "Phân biệt prefer A to B & tend to vs be inclined to",
            keyDistinctionDetail: "prefer A to B nối hai đối tượng bằng to (không dùng than). tend to nói về thói quen lặp lại; be inclined to nêu xu hướng đồng tình hoặc lựa chọn tạm thời.",
            senseIdentifiers: [
                "huyforum.s1.want-to", "huyforum.s1.prefer-a-to-b", "huyforum.s1.tend-to",
                "huyforum.s1.opt-for", "huyforum.s1.prioritise", "huyforum.s1.be-inclined-to"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 2,
            title: "Thời gian và khả năng đáp ứng",
            subtitle: "Có sẵn nguồn lực hay chủ động thu xếp?",
            pageRange: "Trang 4",
            keyDistinctionTitle: "Phân biệt have time for vs make time for & afford / access",
            keyDistinctionDetail: "have time là sẵn có quỹ thời gian; make time là chủ động sắp xếp lại ưu tiên. have access to chỉ quyền/điều kiện sử dụng (chưa chắc đã dùng). can afford dùng được với tiền bạc, thời gian hoặc hệ quả.",
            senseIdentifiers: [
                "huyforum.s2.have-time-for", "huyforum.s2.can-afford", "huyforum.s2.make-time-for",
                "huyforum.s2.have-access-to", "huyforum.s2.be-within-reach", "huyforum.s2.be-out-of-reach"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 3,
            title: "Khó khăn và cách giải quyết",
            subtitle: "Đang giải quyết hay đã vượt qua?",
            pageRange: "Trang 5–6",
            keyDistinctionTitle: "address the issue (không có with) vs deal with & overcome",
            keyDistinctionDetail: "address + problem/issue không dùng with; deal with phải có with. address là bắt tay xử lý; overcome khẳng định đã vượt qua thành công (dùng try to overcome nếu mới nỗ lực).",
            senseIdentifiers: [
                "huyforum.s3.find-it-difficult-to", "huyforum.s3.ask-for-help", "huyforum.s3.struggle-with",
                "huyforum.s3.deal-with", "huyforum.s3.address-a-problem", "huyforum.s3.overcome-an-obstacle"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 4,
            title: "Nguyên nhân và kết quả",
            subtitle: "Nguyên nhân, yếu tố góp phần hay chỉ có liên hệ?",
            pageRange: "Trang 6–7",
            keyDistinctionTitle: "Phân biệt result in vs result from & associated with",
            keyDistinctionDetail: "A Technical fault resulted in a delay ↔ The delay resulted from a technical fault. contribute to khẳng định yếu tố góp phần tạo kết quả; be associated with chỉ nêu mối liên hệ, không kết luận nhân quả. because + mệnh đề ≠ because of + danh từ/V-ing.",
            senseIdentifiers: [
                "huyforum.s4.because-of", "huyforum.s4.make-it-easier", "huyforum.s4.lead-to",
                "huyforum.s4.result-from", "huyforum.s4.contribute-to", "huyforum.s4.be-associated-with"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 5,
            title: "Sự thay đổi",
            subtitle: "Tăng, giảm, ổn định hay được thay thế?",
            pageRange: "Trang 7–8",
            keyDistinctionTitle: "Phân biệt increase to vs increase by & give way to",
            keyDistinctionDetail: "Tăng from £20 to £25 là tăng by £5 (không phải by £25): to chỉ mức cuối, by chỉ độ chênh lệch. level off là chững lại tương đối ổn định. give way to diễn tả sự thay thế hoàn toàn.",
            senseIdentifiers: [
                "huyforum.s5.get-better", "huyforum.s5.get-worse", "huyforum.s5.increase-from-a-to-b",
                "huyforum.s5.fall-from-a-to-b", "huyforum.s5.level-off", "huyforum.s5.give-way-to"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 6,
            title: "So sánh và cân nhắc lựa chọn",
            subtitle: "So về số lượng, chất lượng hay mức quan trọng?",
            pageRange: "Trang 8–9",
            keyDistinctionTitle: "So sánh song song với compared with & nghĩa chuẩn on a par with",
            keyDistinctionDetail: "Compared with the old model, this phone... so hai đối tượng tương ứng (điện thoại với điện thoại), tránh lỗi so pin với điện thoại. on a par with chỉ mức ngang chuẩn chứ không tự mang nghĩa 'xuất sắc'.",
            senseIdentifiers: [
                "huyforum.s6.the-same-as", "huyforum.s6.different-from", "huyforum.s6.compared-with",
                "huyforum.s6.unlike", "huyforum.s6.outweigh", "huyforum.s6.be-on-a-par-with"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 7,
            title: "Học tập và làm việc",
            subtitle: "Biết, quen, theo kịp hay áp dụng được?",
            pageRange: "Trang 9–10",
            keyDistinctionTitle: "Phân biệt used to, be used to và get used to",
            keyDistinctionDetail: "• I used to work at night (thói quen cũ nay bỏ).\n• I'm used to working at night (đã quen).\n• I'm getting used to working at night (đang dần quen). Lưu ý to trong be/get used to đi với V-ing/danh từ.",
            senseIdentifiers: [
                "huyforum.s7.learn-to", "huyforum.s7.get-used-to", "huyforum.s7.keep-up-with",
                "huyforum.s7.put-into-practice", "huyforum.s7.develop-an-understanding-of", "huyforum.s7.build-on"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 8,
            title: "Các mối quan hệ và trách nhiệm",
            subtitle: "Quan tâm, dựa vào hay chịu trách nhiệm?",
            pageRange: "Trang 10–12",
            keyDistinctionTitle: "care about vs take care of & hai nghĩa của get on with",
            keyDistinctionDetail: "care about someone nhấn mạnh sự quan tâm; take care of nhấn mạnh chăm sóc/trông nom. get on with someone = hòa thuận với ai; get on with your work = tiếp tục làm việc.",
            senseIdentifiers: [
                "huyforum.s8.care-about", "huyforum.s8.get-on-with", "huyforum.s8.rely-on",
                "huyforum.s8.be-responsible-for", "huyforum.s8.take-for-granted", "huyforum.s8.take-into-account"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 9,
            title: "Công dụng và hiệu quả",
            subtitle: "Hữu ích, phù hợp, đạt kết quả hay tiết kiệm nguồn lực?",
            pageRange: "Trang 12",
            keyDistinctionTitle: "Phân biệt effective vs efficient & mẫu worth + V-ing",
            keyDistinctionDetail: "effective = đạt được kết quả mong muốn; efficient = tiết kiệm thời gian, công sức, chi phí. Luôn dùng worth reading (không dùng worth to read).",
            senseIdentifiers: [
                "huyforum.s9.be-useful-for", "huyforum.s9.be-worth", "huyforum.s9.benefit-from",
                "huyforum.s9.meet-needs", "huyforum.s9.be-effective-in", "huyforum.s9.an-efficient-way-to"
            ]
        ),
        HuyForumPDFSectionOverview(
            id: 10,
            title: "Ý kiến và bằng chứng",
            subtitle: "Ý kiến, dấu hiệu, bằng chứng hay loại trừ khả năng?",
            pageRange: "Trang 13",
            keyDistinctionTitle: "suggest that, evidence không đếm được & can't rule out X",
            keyDistinctionDetail: "suggest that + dấu hiệu = gợi ra nhận định (khác với suggest + đề nghị). evidence không đếm được (some evidence / a piece of evidence). can't rule out X nghĩa là X vẫn là một khả năng chưa loại trừ.",
            senseIdentifiers: [
                "huyforum.s10.i-think-that", "huyforum.s10.not-be-sure-whether", "huyforum.s10.seem-to",
                "huyforum.s10.suggest-that", "huyforum.s10.provide-evidence-for", "huyforum.s10.rule-out"
            ]
        )
    ]

    public static let haveAccessToSituations: [HuyForumAccessSituationItem] = [
        HuyForumAccessSituationItem(
            id: "home",
            contextTitle: "Ở nhà",
            exampleSentence: "I don't have access to a quiet room at home.",
            vietnameseAnalysis: "Mình không có phòng yên tĩnh để sử dụng."
        ),
        HuyForumAccessSituationItem(
            id: "school",
            contextTitle: "Ở trường",
            exampleSentence: "Students have access to free language classes.",
            vietnameseAnalysis: "Sinh viên có quyền tham gia lớp ngôn ngữ miễn phí; chưa khẳng định tất cả đều tham gia."
        ),
        HuyForumAccessSituationItem(
            id: "work",
            contextTitle: "Ở nơi làm việc",
            exampleSentence: "Only the support team has access to these records.",
            vietnameseAnalysis: "Quyền truy cập hồ sơ được giới hạn cho một nhóm."
        )
    ]

    public static let modelPassages: [HuyForumModelPassage] = [
        HuyForumModelPassage(
            id: "passage_1_personal",
            title: "Bài mẫu 1: Lựa chọn cá nhân",
            categoryBadge: "Mục 11 · Chỗ ở",
            pageLabel: "Trang 14",
            fullEnglishText: "I opted for a flat near the office. The rent is higher, but I can afford it, and the shorter journey gives me more time to cook. For me, that extra time outweighs the extra cost.",
            fullVietnameseText: "Tôi chọn căn hộ gần văn phòng. Tiền thuê cao hơn nhưng tôi trả được và quãng đường đi làm ngắn hơn giúp tôi có thêm thời gian nấu ăn. Với tôi, phần thời gian có thêm đáng giá hơn phần chi phí tăng thêm.",
            discourseAnalysis: "Outweighs so sánh giá trị của thời gian tiết kiệm được với khoản tiền thuê tăng thêm. For me giới hạn nhận định trong hoàn cảnh riêng của người nói.",
            templateParts: [
                "I ", "{{p1_b1}}", " a flat near the office. The rent is higher, but I ", "{{p1_b2}}", " it, and the shorter journey gives me more time to cook. For me, that extra time ", "{{p1_b3}}", " the extra cost."
            ],
            blanks: [
                HuyForumPassageBlank(
                    id: "p1_b1",
                    correctPhrase: "opted for",
                    distractors: ["tended to", "relied on"],
                    explanation: "opt for + danh từ diễn tả việc chọn một phương án trong nhiều lựa chọn (căn hộ gần văn phòng)."
                ),
                HuyForumPassageBlank(
                    id: "p1_b2",
                    correctPhrase: "can afford",
                    distractors: ["can benefit from", "am worth"],
                    explanation: "can afford chỉ khả năng chi trả được mức tiền thuê cao hơn."
                ),
                HuyForumPassageBlank(
                    id: "p1_b3",
                    correctPhrase: "outweighs",
                    distractors: ["levels off", "results from"],
                    explanation: "outweighs so sánh giá trị của phần thời gian có thêm quan trọng hơn chi phí phát sinh."
                )
            ]
        ),
        HuyForumModelPassage(
            id: "passage_2_general",
            title: "Bài mẫu 2: Nhận định chung",
            categoryBadge: "Mục 11 · Khái quát",
            pageLabel: "Trang 14–15",
            fullEnglishText: "Living closer to work can make it easier to cook at home and rest after work. However, higher rents may put this option out of reach for some employees. Whether the time saved outweighs the extra cost depends partly on their income and working hours.",
            fullVietnameseText: "Sống gần chỗ làm có thể giúp việc nấu ăn ở nhà và nghỉ ngơi sau giờ làm dễ dàng hơn. Tuy nhiên, giá thuê cao hơn có thể khiến một số nhân viên không đủ khả năng chọn phương án này. Thời gian tiết kiệm được có đáng hơn phần chi phí tăng thêm hay không còn phần nào phụ thuộc vào thu nhập và giờ làm của họ.",
            discourseAnalysis: "Some employees giới hạn nhóm người được nói tới. Mệnh đề bắt đầu bằng whether cho biết cách đánh giá thời gian và chi phí phụ thuộc vào thu nhập, giờ làm của họ.",
            templateParts: [
                "Living closer to work can ", "{{p2_b1}}", " to cook at home and rest after work. However, higher rents may put this option ", "{{p2_b2}}", " for some employees. Whether the time saved ", "{{p2_b3}}", " the extra cost depends partly on their income and working hours."
            ],
            blanks: [
                HuyForumPassageBlank(
                    id: "p2_b1",
                    correctPhrase: "make it easier",
                    distractors: ["get used to", "be inclined to"],
                    explanation: "Cấu trúc make it easier to + V diễn tả làm cho việc gì trở nên dễ dàng hơn."
                ),
                HuyForumPassageBlank(
                    id: "p2_b2",
                    correctPhrase: "out of reach",
                    distractors: ["within reach", "on a par with"],
                    explanation: "put this option out of reach = khiến phương án này vượt quá khả năng tiếp cận/chi trả."
                ),
                HuyForumPassageBlank(
                    id: "p2_b3",
                    correctPhrase: "outweighs",
                    distractors: ["gives way to", "leads to"],
                    explanation: "outweighs so sánh mức độ đáng giá giữa thời gian tiết kiệm được và chi phí thuê."
                )
            ]
        ),
        HuyForumModelPassage(
            id: "passage_3_shift",
            title: "Bài mẫu 3: Sự thay đổi lựa chọn",
            categoryBadge: "Mục 11 · Lập luận",
            pageLabel: "Trang 15",
            fullEnglishText: "I wanted to join the morning class, but I couldn't afford to lose a day's pay. At first, I thought the evening class would meet my needs. Actually, the late finish would make it difficult to get home, so I opted for the weekend class instead.",
            fullVietnameseText: "Tôi muốn học lớp buổi sáng nhưng không thể mất một ngày lương. Ban đầu tôi nghĩ lớp buổi tối sẽ đáp ứng nhu cầu. Thực ra, giờ tan học muộn sẽ khiến việc về nhà khó khăn, nên tôi chọn lớp cuối tuần.",
            discourseAnalysis: "Người nói mới nêu mong muốn học lớp buổi sáng, chưa cho biết đã tham gia. Sau khi cân nhắc giờ tan học của lớp buổi tối, người nói chọn lớp cuối tuần. At first, actually và instead đánh dấu sự thay đổi lựa chọn này.",
            templateParts: [
                "I ", "{{p3_b1}}", " join the morning class, but I couldn't afford to lose a day's pay. At first, I thought the evening class would ", "{{p3_b2}}", ". Actually, the late finish would make it difficult to get home, so I ", "{{p3_b3}}", " the weekend class instead."
            ],
            blanks: [
                HuyForumPassageBlank(
                    id: "p3_b1",
                    correctPhrase: "wanted to",
                    distractors: ["was used to", "ruled out"],
                    explanation: "wanted to + V diễn tả mong muốn ban đầu (chưa xảy ra)."
                ),
                HuyForumPassageBlank(
                    id: "p3_b2",
                    correctPhrase: "meet my needs",
                    distractors: ["level off", "take into account"],
                    explanation: "meet someone's needs diễn tả việc đáp ứng đúng nhu cầu thời gian/học tập."
                ),
                HuyForumPassageBlank(
                    id: "p3_b3",
                    correctPhrase: "opted for",
                    distractors: ["cared about", "resulted from"],
                    explanation: "opted for chốt lại lựa chọn cuối cùng (lớp cuối tuần) sau khi so sánh."
                )
            ]
        )
    ]

    public static let commonMistakes: [HuyForumCommonMistakeItem] = [
        HuyForumCommonMistakeItem(
            id: "err_1_afford",
            incorrectSentence: "I can't afford buying a new phone.",
            contextNote: "Lỗi cấu trúc động từ theo sau afford",
            correctedSentence: "I can't afford to buy a new phone.",
            grammarRuleSummary: "Mẫu đúng là afford to + V (hoặc afford + danh từ), không dùng V-ing sau afford.",
            distractors: ["I can't afford buy a new phone.", "I can't afford for buying a new phone."]
        ),
        HuyForumCommonMistakeItem(
            id: "err_2_worth",
            incorrectSentence: "This book is worth to read.",
            contextNote: "Lỗi cấu trúc động từ theo sau worth",
            correctedSentence: "This book is worth reading.",
            grammarRuleSummary: "Mẫu chuẩn là be worth + V-ing / danh từ, không dùng to + V.",
            distractors: ["This book is worth read.", "This book is worth for reading."]
        ),
        HuyForumCommonMistakeItem(
            id: "err_3_get_used_to",
            incorrectSentence: "I'm getting used to work here.",
            contextNote: "Nhầm giới từ 'to' với 'to + V nguyên mẫu'",
            correctedSentence: "I'm getting used to working here.",
            grammarRuleSummary: "Trong be/get used to, 'to' là giới từ nên đi kèm V-ing hoặc danh từ (đang dần quen với việc làm ở đây).",
            distractors: ["I used to working here.", "I'm get used to work here."]
        ),
        HuyForumCommonMistakeItem(
            id: "err_4_contribute_to",
            incorrectSentence: "The change contributed to reduce costs.",
            contextNote: "Nhầm giới từ 'to' trong contribute to",
            correctedSentence: "The change contributed to reducing costs.",
            grammarRuleSummary: "To trong contribute to là giới từ; sau đó dùng V-ing hoặc danh từ, không dùng V nguyên mẫu.",
            distractors: ["The change contributed reduce costs.", "The change contributed for reducing costs."]
        ),
        HuyForumCommonMistakeItem(
            id: "err_5_responsible",
            incorrectSentence: "I'm responsible of checking the figures.",
            contextNote: "Dùng sai giới từ sau responsible",
            correctedSentence: "I'm responsible for checking the figures.",
            grammarRuleSummary: "Cấu trúc diễn tả trách nhiệm luôn dùng be responsible for + danh từ / V-ing.",
            distractors: ["I'm responsible with checking the figures.", "I'm responsible to check the figures."]
        ),
        HuyForumCommonMistakeItem(
            id: "err_6_increase_to_by",
            incorrectSentence: "The price increased by £25.",
            contextNote: "Ý định diễn đạt là giá tăng từ mức £20 lên £25",
            correctedSentence: "The price increased to £25.",
            grammarRuleSummary: "'Increased by £25' đúng ngữ pháp nhưng mang nghĩa TĂNG THÊM 25 bảng (thành £45). Dùng 'to £25' (hoặc 'from £20 to £25') để chỉ mức cuối, còn 'by £5' chỉ độ chênh lệch.",
            distractors: ["The price increased from £25.", "The price increased at £25."]
        ),
        HuyForumCommonMistakeItem(
            id: "err_7_effective_efficient",
            incorrectSentence: "The new system is efficient.",
            contextNote: "Ngữ cảnh: mới chỉ biết hệ thống giúp giảm lỗi",
            correctedSentence: "The new system is effective in reducing errors.",
            grammarRuleSummary: "Chỉ biết hệ thống giúp giảm lỗi thì kết luận effective in reducing errors; chưa đủ thông tin về thời gian/nguồn lực để kết luận efficient.",
            distractors: ["The new system is effective to reduce errors.", "The new system is efficient with errors."]
        ),
        HuyForumCommonMistakeItem(
            id: "err_8_association_causation",
            incorrectSentence: "The results prove that X causes Y.",
            contextNote: "Ngữ cảnh: dữ liệu chỉ thấy X và Y đi cùng nhau",
            correctedSentence: "The results show an association between X and Y.",
            grammarRuleSummary: "Không dùng từ vựng để biến một mối liên hệ (association) thành bằng chứng nhân quả (prove causes).",
            distractors: ["The results contribute that X causes Y.", "The results result from X to Y."]
        )
    ]

    public static let additionalPDFTraps: [HuyForumCommonMistakeItem] = [
        HuyForumCommonMistakeItem(
            id: "trap_prefer_than",
            incorrectSentence: "I prefer tea than coffee.",
            contextNote: "So sánh hai lựa chọn với cấu trúc prefer A to B",
            correctedSentence: "I prefer tea to coffee.",
            grammarRuleSummary: "Trong cấu trúc prefer A to B, hai đối tượng được nối bằng 'to' (không dùng 'than').",
            distractors: ["I prefer tea over than coffee.", "I prefer to tea coffee."]
        ),
        HuyForumCommonMistakeItem(
            id: "trap_address_with",
            incorrectSentence: "The team tried to address with the issue.",
            contextNote: "Lỗi thêm giới từ thừa sau động từ address",
            correctedSentence: "The team tried to address the issue.",
            grammarRuleSummary: "Vấn đề đi trực tiếp sau address (address the issue); chỉ deal with mới cần giới từ with (deal with the issue).",
            distractors: ["The team tried to address to the issue.", "The team tried to deal the issue."]
        ),
        HuyForumCommonMistakeItem(
            id: "trap_because_of_clause",
            incorrectSentence: "The match was cancelled because of it rained heavily.",
            contextNote: "Nhầm because (mệnh đề) với because of (danh từ / V-ing)",
            correctedSentence: "The match was cancelled because of heavy rain.",
            grammarRuleSummary: "Sau because là mệnh đề (because it rained); sau because of chỉ dùng danh từ hoặc V-ing (because of heavy rain).",
            distractors: ["The match was cancelled because of rained heavily.", "The match was cancelled because heavy rain."]
        ),
        HuyForumCommonMistakeItem(
            id: "trap_result_in_from",
            incorrectSentence: "A technical fault resulted from a two-hour delay.",
            contextNote: "Ý định: Lỗi kỹ thuật GÂY RA việc chậm trễ (đảo ngược nguyên nhân – kết quả)",
            correctedSentence: "A technical fault resulted in a two-hour delay.",
            grammarRuleSummary: "Nguyên nhân + result in + Kết quả. Kết quả + result from + Nguyên nhân — đổi in và from sẽ đảo ngược quan hệ nhân quả.",
            distractors: ["The delay resulted in a technical fault.", "A technical fault contributed from a delay."]
        ),
        HuyForumCommonMistakeItem(
            id: "trap_compared_parallel",
            incorrectSentence: "Compared with the old model, the battery life is much longer.",
            contextNote: "So sánh thiếu đối xứng đối tượng sau Compared with...",
            correctedSentence: "Compared with the old model, this phone has a longer battery life.",
            grammarRuleSummary: "Cần đặt đúng đối tượng tương ứng ngay sau dấu phẩy (so điện thoại mới với mẫu cũ, tránh so pin với cả chiếc điện thoại).",
            distractors: ["Compared with the old model, charging time is the battery.", "Compared to old model, longer battery life works."]
        ),
        HuyForumCommonMistakeItem(
            id: "trap_care_take_care",
            incorrectSentence: "Who will care about the baby while you are at work?",
            contextNote: "Ý định: Ai sẽ TRÔNG NOM / CHĂM SÓC em bé?",
            correctedSentence: "Who will take care of the baby while you are at work?",
            grammarRuleSummary: "care about nhấn mạnh sự quan tâm/coi trọng; take care of nhấn mạnh hành động chăm sóc, trông nom trực tiếp.",
            distractors: ["Who will take for granted the baby?", "Who will rely on caring about the baby?"]
        )
    ]

    public static var allContextualTraps: [HuyForumCommonMistakeItem] {
        commonMistakes + additionalPDFTraps
    }

    public struct WordContextualPDFGuide: Sendable, Equatable {
        public let sectionOverview: HuyForumPDFSectionOverview
        public let mistakeTrap: HuyForumCommonMistakeItem?
        public let matchingPassages: [HuyForumModelPassage]
        public let accessSituations: [HuyForumAccessSituationItem]
    }

    /// Bản đồ ánh xạ từ đơn / cụm từ phổ biến trong kho 5.000 từ về đúng Nhóm kiến thức, Bẫy lỗi (Mục 12) và Đoạn văn mẫu (Mục 11) của PDF.
    private static let rootKeywordBindings: [(keywords: [String], sectionID: Int, mistakeID: String?, passageBlankTokens: [String], includeAccessTable: Bool)] = [
        (["afford", "can afford"], 2, "err_1_afford", ["can afford"], false),
        (["worth", "be worth"], 9, "err_2_worth", [], false),
        (["get used to", "used"], 7, "err_3_get_used_to", [], false),
        (["contribute", "contribute to"], 4, "err_4_contribute_to", [], false),
        (["responsible", "be responsible for", "responsibility"], 8, "err_5_responsible", [], false),
        (["increase", "increase from a to b", "fall from a to b"], 5, "err_6_increase_to_by", [], false),
        (["effective", "be effective in", "efficient", "an efficient way to"], 9, "err_7_effective_efficient", [], false),
        (["evidence", "provide evidence for", "associate", "be associated with", "association", "rule out"], 10, "err_8_association_causation", [], false),
        (["prefer", "prefer a to b"], 1, "trap_prefer_than", [], false),
        (["address", "address a problem", "deal with", "overcome", "obstacle", "struggle", "difficult", "find it difficult to"], 3, "trap_address_with", ["want", "meet my needs", "opted for"], false),
        (["because of", "because"], 4, "trap_because_of_clause", [], false),
        (["result", "result from", "result in", "lead to"], 4, "trap_result_in_from", [], false),
        (["compare", "compared with", "unlike", "different from", "the same as", "on a par with", "par"], 6, "trap_compared_parallel", [], false),
        (["outweigh"], 6, nil, ["outweighs"], false),
        (["opt for", "opt", "option"], 1, nil, ["opted for"], false),
        (["want to", "want", "tend", "tend to", "prioritise", "prioritize", "incline", "inclined", "be inclined to"], 1, "trap_prefer_than", ["wanted to"], false),
        (["have access to", "access", "accessible"], 2, nil, [], true),
        (["have time for", "make time for", "be within reach", "be out of reach", "reach", "make it easier"], 2, nil, ["out of reach", "make it easier"], false),
        (["get better", "get worse", "level off", "give way to"], 5, "err_6_increase_to_by", [], false),
        (["learn to", "keep up with", "put into practice", "practice", "develop an understanding of", "build on"], 7, "err_3_get_used_to", [], false),
        (["care about", "care", "get on with", "rely on", "rely", "take for granted", "take into account", "account"], 8, "trap_care_take_care", [], false),
        (["be useful for", "useful", "benefit from", "benefit", "meet needs"], 9, "err_2_worth", ["meet my needs"], false),
        (["i think that", "not be sure whether", "seem", "seem to", "suggest", "suggest that"], 10, "err_8_association_causation", [], false)
    ]

    /// Tìm tri thức ngữ cảnh PDF (Hộp phân biệt + Lỗi cần tránh + Đoạn văn mẫu + Tình huống) gắn trực tiếp cho bất kỳ `VocabularyWord` nào.
    public static func contextualGuide(for word: VocabularyWord) -> WordContextualPDFGuide? {
        let lowerTerm = word.word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let sid = word.senseIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""

        var matchedSection: HuyForumPDFSectionOverview? = sections.first { section in
            !sid.isEmpty && section.senseIdentifiers.contains(sid)
        }
        var mistakeID: String? = nil
        var passageBlankTokens: [String] = []
        var includeAccessTable = (sid == "huyforum.s2.have-access-to" || lowerTerm == "access" || lowerTerm == "have access to")

        // Khớp trực tiếp theo rootKeywordBindings
        let tokens = lowerTerm.split(whereSeparator: { !$0.isLetter && $0 != "'" }).map(String.init)
        for binding in rootKeywordBindings {
            let exactHit = binding.keywords.contains(lowerTerm)
            let tokenHit = binding.keywords.contains(where: { kw in !kw.contains(" ") && tokens.contains(kw) })
            if exactHit || tokenHit {
                if matchedSection == nil {
                    matchedSection = sections.first(where: { $0.id == binding.sectionID })
                }
                if mistakeID == nil { mistakeID = binding.mistakeID }
                passageBlankTokens.append(contentsOf: binding.passageBlankTokens)
                if binding.includeAccessTable { includeAccessTable = true }
                if exactHit { break }
            }
        }

        // Bổ sung đặc thù cho `find it difficult to` trong Passage 3 (contains "make it difficult to")
        if sid == "huyforum.s3.find-it-difficult-to" {
            passageBlankTokens = ["wanted to", "opted for"]
        }

        guard let section = matchedSection else { return nil }
        let trap = mistakeID.flatMap { id in allContextualTraps.first(where: { $0.id == id }) }
        let matchedPassages: [HuyForumModelPassage] = modelPassages.filter { passage in
            let textLow = passage.fullEnglishText.lowercased()
            if passageBlankTokens.contains(where: { token in
                passage.blanks.contains(where: { $0.correctPhrase.lowercased().contains(token) }) || textLow.contains(token)
            }) {
                return true
            }
            if sid == "huyforum.s1.opt-for" || sid == "huyforum.s2.can-afford" || sid == "huyforum.s6.outweigh"
                || sid == "huyforum.s4.make-it-easier" || sid == "huyforum.s2.be-out-of-reach"
                || sid == "huyforum.s1.want-to" || sid == "huyforum.s9.meet-needs" {
                let normalizedPhrase = lowerTerm.replacingOccurrences(of: "be ", with: "").replacingOccurrences(of: "meet needs", with: "meet my needs")
                return textLow.contains(normalizedPhrase)
            }
            return false
        }

        return WordContextualPDFGuide(
            sectionOverview: section,
            mistakeTrap: trap,
            matchingPassages: matchedPassages,
            accessSituations: includeAccessTable ? haveAccessToSituations : []
        )
    }

    /// Trả về câu đoạn văn hoàn chỉnh đã chừa đúng 1 chỗ trống `[ ______ ]` tương ứng với từ/cụm đang học (Mục 11 PDF).
    public static func primaryPassageBlank(for word: VocabularyWord) -> (passage: HuyForumModelPassage, blank: HuyForumPassageBlank, clozeText: String)? {
        guard let guide = contextualGuide(for: word),
              let passage = guide.matchingPassages.first else {
            return nil
        }
        let lowerTerm = word.word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let sid = word.senseIdentifier?.lowercased() ?? ""
        let chosenBlank = passage.blanks.first(where: { blank in
            let bLow = blank.correctPhrase.lowercased()
            return bLow.contains(lowerTerm) || lowerTerm.contains(bLow)
                || (sid.contains("want-to") && bLow.contains("wanted to"))
                || (sid.contains("opt-for") && bLow.contains("opted for"))
                || (sid.contains("meet-needs") && bLow.contains("meet my needs"))
                || (sid.contains("find-it-difficult-to") && bLow.contains("opted for"))
        }) ?? passage.blanks.first

        guard let targetBlank = chosenBlank else { return nil }
        var rendered = ""
        for part in passage.templateParts {
            if part.hasPrefix("{{") && part.hasSuffix("}}") {
                let bID = String(part.dropFirst(2).dropLast(2))
                if bID == targetBlank.id {
                    rendered += "[ ______ ]"
                } else if let other = passage.blanks.first(where: { $0.id == bID }) {
                    rendered += other.correctPhrase
                }
            } else {
                rendered += part
            }
        }
        return (passage, targetBlank, rendered)
    }

    /// Truy vấn danh sách `VocabularyWord` đã tích hợp từ `Huy_Forum_Vocabulary.pdf` theo từng nhóm (hoặc toàn bộ 60 cụm).
    @MainActor
    public static func fetchWords(forSection sectionID: Int?, in context: ModelContext) -> [VocabularyWord] {
        let allWords = (try? context.fetch(FetchDescriptor<VocabularyWord>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
        let targetIDs: [String]
        if let sectionID, let section = sections.first(where: { $0.id == sectionID }) {
            targetIDs = section.senseIdentifiers
        } else {
            targetIDs = sections.flatMap(\.senseIdentifiers)
        }
        let lookup = Dictionary(uniqueKeysWithValues: targetIDs.enumerated().map { ($1, $0) })
        return allWords
            .filter { word in
                guard let sid = word.senseIdentifier else { return false }
                return lookup[sid] != nil
            }
            .sorted { lhs, rhs in
                let lIdx = lhs.senseIdentifier.flatMap { lookup[$0] } ?? Int.max
                let rIdx = rhs.senseIdentifier.flatMap { lookup[$0] } ?? Int.max
                return lIdx < rIdx
            }
    }
}
